import 'dart:math' as math;
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n.dart';

/// Efecto que se aplica a la voz en el video grabado.
enum VoiceEffect {
  natural('Natural', 'Tu voz tal cual'),
  estudio('Estudio', 'EQ + compresor: más clara y presente'),
  reverb('Reverb', 'Estudio + reverb de sala'),
  hall('Gran sala', 'Estudio + reverb amplia, tipo escenario');

  const VoiceEffect(this._label, this._hint);
  final String _label;
  final String _hint;
  String get label => t(_label);
  String get hint => t(_hint);

  static const _key = 'voice_effect_v1';

  static Future<VoiceEffect> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_key);
      return VoiceEffect.values.firstWhere((e) => e.name == name, orElse: () => VoiceEffect.estudio);
    } catch (_) {
      return VoiceEffect.estudio;
    }
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, name);
    } catch (_) {}
  }
}

/// Procesa la voz (PCM16 mono) en tiempo real para el video:
/// - EQ de estudio: saca el retumbe grave (<90 Hz), baja un poco el
///   "barro" (300 Hz), suma presencia (3,5 kHz) y aire (10 kHz);
/// - compresor suave: iguala las partes fuertes y las suaves;
/// - reverb (Freeverb simplificado): 4 filtros peine + 2 pasa-todo.
class VoiceFxProcessor {
  VoiceFxProcessor(this.effect, {this.sampleRate = 44100}) {
    final sr = sampleRate.toDouble();
    _hp = _Biquad.highPass(sr, 90, 0.707);
    _mud = _Biquad.peak(sr, 300, 1.0, -2.5);
    _presence = _Biquad.peak(sr, 3500, 1.0, 3.0);
    _air = _Biquad.highShelf(sr, 10000, 3.0);
    final scale = sr / 44100;
    final hall = effect == VoiceEffect.hall;
    _combs = [
      for (final d in const [1116, 1188, 1277, 1356])
        _Comb((d * scale * (hall ? 1.25 : 1)).round(), hall ? 0.86 : 0.78, 0.3),
    ];
    _allpasses = [
      for (final d in const [556, 441]) _Allpass((d * scale).round(), 0.5),
    ];
    _preDelay = Float32List((sr * (hall ? 0.035 : 0.02)).round());
    _wet = switch (effect) {
      VoiceEffect.reverb => 0.2,
      VoiceEffect.hall => 0.3,
      _ => 0.0,
    };
  }

  final VoiceEffect effect;
  final int sampleRate;

  late final _Biquad _hp;
  late final _Biquad _mud;
  late final _Biquad _presence;
  late final _Biquad _air;
  late final List<_Comb> _combs;
  late final List<_Allpass> _allpasses;
  late final Float32List _preDelay;
  int _preIndex = 0;
  late final double _wet;
  double _envelope = 0;

  Uint8List process(Uint8List pcm16) {
    if (effect == VoiceEffect.natural || pcm16.lengthInBytes < 2) return pcm16;
    final input = ByteData.sublistView(pcm16);
    final count = pcm16.lengthInBytes ~/ 2;
    final out = Uint8List(count * 2);
    final output = ByteData.sublistView(out);
    for (var i = 0; i < count; i++) {
      var x = _shape(input.getInt16(i * 2, Endian.little) / 32768.0) * 1.5;
      if (_wet > 0) x = x * (1 - _wet * 0.5) + _reverbWet(x) * _wet;

      // Limitador suave para que nunca sature.
      x = x.abs() < 0.8 ? x : x.sign * (0.8 + 0.2 * _tanh((x.abs() - 0.8) / 0.2));
      output.setInt16(i * 2, (x.clamp(-1.0, 1.0) * 32767).round(), Endian.little);
    }
    return out;
  }

  /// EQ de estudio + compresor suave (umbral -18 dB, 3:1) de una muestra.
  /// En "Natural" solo saca el retumbe grave.
  double _shape(double x) {
    if (effect == VoiceEffect.natural) return _hp.process(x);
    x = _air.process(_presence.process(_mud.process(_hp.process(x))));
    final level = x.abs();
    _envelope += (level - _envelope) * (level > _envelope ? 0.01 : 0.0005);
    const threshold = 0.126; // -18 dB
    if (_envelope <= threshold) return x;
    return x * math.pow(_envelope / threshold, 1 / 3 - 1).toDouble();
  }

  /// La parte "mojada" de la reverb para [x].
  double _reverbWet(double x) {
    final delayed = _preDelay[_preIndex];
    _preDelay[_preIndex] = x;
    _preIndex = (_preIndex + 1) % _preDelay.length;
    var r = 0.0;
    for (final comb in _combs) {
      r += comb.process(delayed);
    }
    r *= 0.25;
    for (final ap in _allpasses) {
      r = ap.process(r);
    }
    return r;
  }

  static double _tanh(double v) {
    final e = math.exp(2 * v);
    return (e - 1) / (e + 1);
  }
}

/// Mezcla y master del audio del video: tu voz (con su efecto) + el piano
/// guia, como en un estudio:
/// - voz: puerta suave (entre frase y frase baja el ruido y lo que el
///   microfono oye del parlante), nivelador (misma presencia cantes cerca o
///   lejos), EQ y compresor del efecto elegido;
/// - piano: las notas reales, ubicadas donde las escuchaste, ~7 dB debajo
///   de la voz y sin graves que embarren;
/// - los dos pasan por la MISMA sala estereo (Freeverb completa: la voz un
///   poco mas), asi suenan en el mismo lugar y con amplitud;
/// - master: compresor de bus 2:1 y limitador a -1 dB (fuerte y parejo,
///   sin saturar nunca).
///
/// Con [channels] = 2 devuelve PCM16 estereo intercalado (L, R).
class VideoMixer {
  VideoMixer(VoiceEffect effect, {this.sampleRate = 44100, this.channels = 1})
    : _fx = VoiceFxProcessor(effect, sampleRate: sampleRate),
      _pianoHp = _Biquad.highPass(sampleRate.toDouble(), 70, 0.707),
      _room = _StereoRoom(
        sampleRate,
        size: effect == VoiceEffect.hall ? 0.88 : (effect == VoiceEffect.reverb ? 0.82 : 0.7),
        damp: effect == VoiceEffect.hall ? 0.22 : 0.3,
        preDelaySeconds: effect == VoiceEffect.hall ? 0.035 : 0.018,
      ),
      _wet = switch (effect) {
        VoiceEffect.natural => 0.0,
        VoiceEffect.estudio => 0.08,
        VoiceEffect.reverb => 0.22,
        VoiceEffect.hall => 0.32,
      } {
    final sr = sampleRate.toDouble();
    double coef(double seconds) => 1 - math.exp(-1 / (seconds * sr));
    _gateOpen = coef(0.008);
    _gateClose = coef(0.18);
    _gateHoldSamples = (0.3 * sr).round();
    _levelTrack = coef(0.4);
    _levelGlide = coef(0.6);
    _busAttack = coef(0.01);
    _busRelease = coef(0.2);
    _limiterRelease = coef(0.08);
    _fadeSamples = (0.025 * sr).round();
  }

  final int sampleRate;
  final int channels;
  final VoiceFxProcessor _fx;
  final _Biquad _pianoHp;
  final _StereoRoom _room;
  final double _wet;
  final _clock = Stopwatch()..start();
  final Map<int, Float32List> _samples = {};
  final List<_PianoVoice> _voices = [];
  final List<(int, int)> _pending = [];

  /// Lo marca la pantalla con el detector de afinacion: hay voz cantando.
  bool voiceActive = false;

  // Nivel de la voz (RMS antes del EQ) y del piano (pico de cada muestra).
  static const _voiceTarget = 0.08;
  static const _voiceMakeup = 1.4;
  static const _pianoRms = 0.16;
  static const _pianoLevel = 0.35;
  static const _gateFloor = 0.35; // -9 dB entre frases
  // +9 dB como mucho: lo que el microfono oye del parlante (el piano) no
  // llega a sonar como una segunda voz si nadie canta.
  static const _maxBoost = 2.8;
  static const _busThreshold = 0.25; // -12 dB
  static const _ceiling = 0.89; // -1 dB

  /// Lo que tarda el parlante en sonar + lo que tarda el microfono en
  /// llegar (lo mide [LatencyMeter] en la cuenta regresiva).
  int latencyUs = 250000;

  late final double _gateOpen;
  late final double _gateClose;
  late final int _gateHoldSamples;
  late final double _levelTrack;
  late final double _levelGlide;
  late final double _busAttack;
  late final double _busRelease;
  late final double _limiterRelease;
  late final int _fadeSamples;

  double _gate = _gateFloor;
  int _holdLeft = 0;
  double _power = 0;
  double _level = 1.0;
  double _bus = 0;
  double _limiter = 1;

  bool get hasPiano => _samples.isNotEmpty;

  // Pista de karaoke (estereo intercalado) y cuando empezo a sonar.
  Int16List? _backing;
  int? _backingStartedAt;
  double _backingGain = 1;

  /// La pista empezo a sonar en el celular (karaoke).
  void startBacking() => _backingStartedAt = _clock.elapsedMicroseconds;

  /// La pista decodificada (PCM16 estereo intercalado a [sampleRate]). Se
  /// nivela unos 4 dB debajo de la voz: la voz siempre adelante.
  void setBacking(Int16List stereo) {
    if (stereo.isEmpty) return;
    var power = 0.0;
    var n = 0;
    for (var i = 0; i < stereo.length; i += 16) {
      final v = stereo[i] / 32768;
      power += v * v;
      n++;
    }
    final rms = math.sqrt(power / math.max(1, n));
    _backingGain = rms <= 1e-4 ? 1 : (0.075 / rms).clamp(0.05, 2.0);
    _backing = stereo;
  }

  /// Muestras del piano por nota MIDI. Se igualan por volumen (no por
  /// pico): en el piano real las notas agudas suenan ~10 dB mas bajo.
  void addPianoSamples(Map<int, Float32List> samples) {
    samples.forEach((midi, data) {
      if (data.isEmpty) return;
      final body = math.min(data.length, (0.6 * sampleRate).round());
      var power = 0.0;
      var peak = 1e-4;
      for (var i = 0; i < data.length; i++) {
        if (i < body) power += data[i] * data[i];
        peak = math.max(peak, data[i].abs());
      }
      final rms = math.max(1e-4, math.sqrt(power / body));
      final scale = math.min(_pianoRms / rms, 1 / peak);
      _samples[midi] = Float32List.fromList([for (final s in data) s * scale]);
    });
  }

  /// Una nota del piano que acaba de sonar en el celular.
  void playNote(int midi) => _pending.add((midi, _clock.elapsedMicroseconds));

  /// Un bloque PCM16 mono del microfono -> el mismo bloque ya mezclado
  /// (mono o estereo segun [channels]).
  Uint8List process(Uint8List pcm16) {
    final count = pcm16.lengthInBytes ~/ 2;
    if (count == 0) return pcm16;

    // El video ubica este bloque terminando ahora: las notas van en su lugar.
    final chunkStartUs = _clock.elapsedMicroseconds - count * 1000000 ~/ sampleRate;
    for (final (midi, playedAt) in _pending) {
      final data = _samples[midi];
      if (data == null) continue;
      // Como el piano de la app: 3 voces, la mas vieja se apaga.
      final sounding = [
        for (final v in _voices)
          if (v.fade < 0) v,
      ];
      for (var k = 0; k < sounding.length - 2; k++) {
        sounding[k].fade = _fadeSamples;
      }
      final delay = ((playedAt + latencyUs - chunkStartUs) * sampleRate / 1e6).round();
      _voices.add(_PianoVoice(data, math.max(0, delay), _fadeSamples));
    }
    _pending.clear();

    final input = ByteData.sublistView(pcm16);
    final singing = voiceActive;
    if (singing) _holdLeft = _gateHoldSamples;
    final backing = _backing;
    final backingStart = _backingStartedAt;
    // Donde va la pista en este bloque: donde la escuchaste.
    final backingFrame = backing == null || backingStart == null
        ? null
        : ((chunkStartUs - backingStart - latencyUs) * sampleRate / 1e6).round();
    final wet = _wet;
    final out = Uint8List(count * 2 * channels);
    final output = ByteData.sublistView(out);
    for (var i = 0; i < count; i++) {
      final x = input.getInt16(i * 2, Endian.little) / 32768.0;

      // Voz: puerta suave + nivelador (solo aprende mientras cantas).
      final open = _holdLeft > 0;
      if (open) _holdLeft--;
      final gateTarget = open ? 1.0 : _gateFloor;
      _gate += (gateTarget - _gate) * (gateTarget > _gate ? _gateOpen : _gateClose);
      if (singing) {
        _power += (x * x - _power) * _levelTrack;
        final rms = math.sqrt(_power);
        if (rms > 0.003) _level += ((_voiceTarget / rms).clamp(0.25, _maxBoost) - _level) * _levelGlide;
      }
      final voice = _fx._shape(x * _gate * _level) * _voiceMakeup;

      // Piano.
      var piano = 0.0;
      for (final v in _voices) {
        piano += v.next();
      }
      piano = _pianoHp.process(piano) * _pianoLevel;

      // Mismo ambiente (estereo) para los dos; el piano un poco mas adentro.
      final dry = voice * (1 - wet * 0.5) + piano * (1 - wet * 0.35);
      var left = dry;
      var right = dry;
      if (wet > 0) {
        _room.process(voice + piano * 0.9);
        left += _room.left * wet;
        right += _room.right * wet;
      }
      if (backingFrame != null) {
        final f = backingFrame + i;
        if (f >= 0 && f * 2 + 1 < backing!.length) {
          left += backing[f * 2] / 32768 * _backingGain;
          right += backing[f * 2 + 1] / 32768 * _backingGain;
        }
      }

      // Master: compresor de bus 2:1 + limitador a -1 dB (enlazados L/R).
      final level = math.max(left.abs(), right.abs());
      _bus += (level - _bus) * (level > _bus ? _busAttack : _busRelease);
      final busGain = (_bus > _busThreshold ? math.sqrt(_busThreshold / _bus) : 1.0) * 1.2;
      left *= busGain;
      right *= busGain;
      final peak = math.max(left.abs(), right.abs());
      if (peak * _limiter > _ceiling) {
        _limiter = _ceiling / peak;
      } else {
        _limiter += (1 - _limiter) * _limiterRelease;
      }
      left *= _limiter;
      right *= _limiter;
      if (channels == 2) {
        output.setInt16(i * 4, (left.clamp(-1.0, 1.0) * 32767).round(), Endian.little);
        output.setInt16(i * 4 + 2, (right.clamp(-1.0, 1.0) * 32767).round(), Endian.little);
      } else {
        output.setInt16(i * 2, (((left + right) / 2).clamp(-1.0, 1.0) * 32767).round(), Endian.little);
      }
    }
    _voices.removeWhere((v) => v.done);
    return out;
  }
}

/// Sala estereo (Freeverb de Jezar completa: 8 peines + 4 pasa-todo por
/// canal, el derecho un poco corrido para dar amplitud).
class _StereoRoom {
  _StereoRoom(int sampleRate, {required double size, required double damp, required double preDelaySeconds}) {
    final scale = sampleRate / 44100;
    const combs = [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617];
    const allpasses = [556, 441, 341, 225];
    const spread = 23;
    _combL = [for (final d in combs) _Comb((d * scale).round(), size, damp)];
    _combR = [for (final d in combs) _Comb(((d + spread) * scale).round(), size, damp)];
    _apL = [for (final d in allpasses) _Allpass((d * scale).round(), 0.5)];
    _apR = [for (final d in allpasses) _Allpass(((d + spread) * scale).round(), 0.5)];
    _preDelay = Float32List(math.max(1, (preDelaySeconds * sampleRate).round()));
  }

  late final List<_Comb> _combL;
  late final List<_Comb> _combR;
  late final List<_Allpass> _apL;
  late final List<_Allpass> _apR;
  late final Float32List _preDelay;
  int _preIndex = 0;
  double left = 0;
  double right = 0;

  void process(double x) {
    final input = _preDelay[_preIndex] * 0.5;
    _preDelay[_preIndex] = x;
    _preIndex = (_preIndex + 1) % _preDelay.length;
    var l = 0.0;
    var r = 0.0;
    for (var i = 0; i < 8; i++) {
      l += _combL[i].process(input);
      r += _combR[i].process(input);
    }
    l *= 0.25;
    r *= 0.25;
    for (var i = 0; i < 4; i++) {
      l = _apL[i].process(l);
      r = _apR[i].process(r);
    }
    left = l;
    right = r;
  }
}

/// Mide cuanto tarda el sonido del piano en volver por el microfono
/// (parlante + aire + microfono): en la cuenta regresiva suenan 3 notas y
/// se busca, despues de cada una, donde sube la energia del microfono.
class LatencyMeter {
  LatencyMeter(this.sampleRate);
  final int sampleRate;
  final _clock = Stopwatch()..start();
  final List<int> _notes = [];
  final List<int> _frameTimes = [];
  final List<double> _frameEnergy = [];
  static const _frameUs = 10000;

  /// Una nota acaba de mandarse a sonar ([atUs] solo para pruebas).
  void addNote({int? atUs}) => _notes.add(atUs ?? _clock.elapsedMicroseconds);

  /// Un bloque del microfono, que termina ahora ([endUs] solo para pruebas).
  void addAudio(Float32List chunk, {int? endUs}) {
    final frame = sampleRate * _frameUs ~/ 1000000;
    final startUs = (endUs ?? _clock.elapsedMicroseconds) - chunk.length * 1000000 ~/ sampleRate;
    for (var s = 0; s + frame <= chunk.length; s += frame) {
      var power = 0.0;
      for (var i = s; i < s + frame; i++) {
        power += chunk[i] * chunk[i];
      }
      _frameTimes.add(startUs + s * 1000000 ~/ sampleRate);
      _frameEnergy.add(math.sqrt(power / frame));
    }
  }

  /// La demora medida, o null si no se escucho el piano (auriculares,
  /// volumen en cero, mucho ruido).
  int? estimateUs() {
    if (_notes.length < 2 || _frameTimes.length < 20) return null;
    // Cuanto sube la energia en cada cuadro (inicio de un sonido).
    final rise = [
      for (var i = 0; i < _frameEnergy.length; i++) i == 0 ? 0.0 : math.max(0.0, _frameEnergy[i] - _frameEnergy[i - 1]),
    ];
    double riseAt(int timeUs) {
      var best = 0.0;
      for (var i = 0; i < _frameTimes.length; i++) {
        if ((_frameTimes[i] - timeUs).abs() <= _frameUs) best = math.max(best, rise[i]);
      }
      return best;
    }

    final scores = <int, double>{};
    var counted = 0;
    for (final note in _notes) {
      if (_frameTimes.last < note + 600000) continue;
      // Normalizado por nota: todas pesan igual.
      final window = [for (var lag = 40000; lag <= 600000; lag += _frameUs) riseAt(note + lag)];
      final top = window.reduce(math.max);
      if (top <= 0.002) continue;
      counted++;
      for (var k = 0; k < window.length; k++) {
        final lag = 40000 + k * _frameUs;
        scores[lag] = (scores[lag] ?? 0) + window[k] / top;
      }
    }
    if (counted < 2) return null;
    final best = scores.entries.reduce((a, b) => a.value >= b.value ? a : b);
    // Tiene que coincidir en (casi) todas las notas.
    if (best.value < counted * 0.75) return null;
    return best.key;
  }
}

class _PianoVoice {
  _PianoVoice(this.data, this.delay, this.fadeLength);
  final Float32List data;
  final int fadeLength;
  int delay;
  int pos = 0;

  /// Muestras que le quedan al fundido de salida (-1 = sonando normal).
  int fade = -1;
  bool done = false;

  double next() {
    if (done) return 0;
    if (delay > 0) {
      delay--;
      return 0;
    }
    if (pos >= data.length || fade == 0) {
      done = true;
      return 0;
    }
    var s = data[pos++];
    if (fade > 0) {
      s *= fade / fadeLength;
      fade--;
    }
    return s;
  }
}

/// Filtro biquad (formulas de Robert Bristow-Johnson).
class _Biquad {
  _Biquad(this.b0, this.b1, this.b2, this.a1, this.a2);

  factory _Biquad.highPass(double sr, double f, double q) {
    final w = 2 * math.pi * f / sr;
    final alpha = math.sin(w) / (2 * q);
    final cosw = math.cos(w);
    final a0 = 1 + alpha;
    return _Biquad((1 + cosw) / 2 / a0, -(1 + cosw) / a0, (1 + cosw) / 2 / a0, -2 * cosw / a0, (1 - alpha) / a0);
  }

  factory _Biquad.peak(double sr, double f, double q, double gainDb) {
    final a = math.pow(10, gainDb / 40).toDouble();
    final w = 2 * math.pi * f / sr;
    final alpha = math.sin(w) / (2 * q);
    final cosw = math.cos(w);
    final a0 = 1 + alpha / a;
    return _Biquad((1 + alpha * a) / a0, -2 * cosw / a0, (1 - alpha * a) / a0, -2 * cosw / a0, (1 - alpha / a) / a0);
  }

  factory _Biquad.highShelf(double sr, double f, double gainDb) {
    final a = math.pow(10, gainDb / 40).toDouble();
    final w = 2 * math.pi * f / sr;
    final cosw = math.cos(w);
    final alpha = math.sin(w) / 2 * math.sqrt(2);
    final sq = 2 * math.sqrt(a) * alpha;
    final a0 = (a + 1) - (a - 1) * cosw + sq;
    return _Biquad(
      a * ((a + 1) + (a - 1) * cosw + sq) / a0,
      -2 * a * ((a - 1) + (a + 1) * cosw) / a0,
      a * ((a + 1) + (a - 1) * cosw - sq) / a0,
      2 * ((a - 1) - (a + 1) * cosw) / a0,
      ((a + 1) - (a - 1) * cosw - sq) / a0,
    );
  }

  final double b0, b1, b2, a1, a2;
  double _x1 = 0, _x2 = 0, _y1 = 0, _y2 = 0;

  double process(double x) {
    final y = b0 * x + b1 * _x1 + b2 * _x2 - a1 * _y1 - a2 * _y2;
    _x2 = _x1;
    _x1 = x;
    _y2 = _y1;
    _y1 = y;
    return y;
  }
}

class _Comb {
  _Comb(int size, this.feedback, this.damp) : _buffer = Float32List(math.max(1, size));
  final Float32List _buffer;
  final double feedback;
  final double damp;
  int _index = 0;
  double _store = 0;

  double process(double x) {
    final y = _buffer[_index];
    _store = y * (1 - damp) + _store * damp;
    _buffer[_index] = x + _store * feedback;
    _index = (_index + 1) % _buffer.length;
    return y;
  }
}

class _Allpass {
  _Allpass(int size, this.feedback) : _buffer = Float32List(math.max(1, size));
  final Float32List _buffer;
  final double feedback;
  int _index = 0;

  double process(double x) {
    final b = _buffer[_index];
    final y = -x + b;
    _buffer[_index] = x + b * feedback;
    _index = (_index + 1) % _buffer.length;
    return y;
  }
}
