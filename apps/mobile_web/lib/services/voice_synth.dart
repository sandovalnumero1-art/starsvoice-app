import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import 'technique_academy.dart';

/// Un ejemplo sonoro sintetizado: altura (MIDI continuo) y volumen (0-1) en
/// funcion del tiempo (s). Sirve para lo que el piano no puede tocar:
/// vibrato, glissando, crescendo.
class SynthDemo {
  const SynthDemo(this.label, this.seconds, this.midiAt, {this.ampAt});
  final String label;
  final double seconds;
  final double Function(double t) midiAt;
  final double Function(double t)? ampAt;

  /// Curva de altura muestreada (para dibujarla).
  List<double> curve(int n) => [for (var i = 0; i < n; i++) midiAt(seconds * i / (n - 1))];
}

class VoiceSynth {
  static const _sr = 22050;
  static const _harm = [1.0, 0.55, 0.42, 0.28, 0.18, 0.11, 0.07, 0.04];

  /// WAV mono de 16 bits con un timbre parecido a una voz en "u/o".
  static Uint8List render(SynthDemo d) {
    final n = (d.seconds * _sr).round();
    final out = Int16List(n);
    var phase = 0.0;
    final fade = (_sr * 0.04).round();
    for (var i = 0; i < n; i++) {
      final t = i / _sr;
      final f = 440 * math.pow(2, (d.midiAt(t) - 69) / 12);
      phase += 2 * math.pi * f / _sr;
      var v = 0.0;
      for (var k = 0; k < _harm.length; k++) {
        v += _harm[k] * math.sin(phase * (k + 1));
      }
      var a = (d.ampAt?.call(t) ?? 0.8) * 0.33;
      if (i < fade) a *= i / fade;
      if (i > n - fade) a *= (n - i) / fade;
      out[i] = (v * a * 32767).round().clamp(-32768, 32767);
    }
    final data = out.buffer.asUint8List();
    final b = ByteData(44 + data.length);
    void s(int o, String x) {
      for (var i = 0; i < x.length; i++) {
        b.setUint8(o + i, x.codeUnitAt(i));
      }
    }

    s(0, 'RIFF');
    b.setUint32(4, 36 + data.length, Endian.little);
    s(8, 'WAVE');
    s(12, 'fmt ');
    b.setUint32(16, 16, Endian.little);
    b.setUint16(20, 1, Endian.little);
    b.setUint16(22, 1, Endian.little);
    b.setUint32(24, _sr, Endian.little);
    b.setUint32(28, _sr * 2, Endian.little);
    b.setUint16(32, 2, Endian.little);
    b.setUint16(34, 16, Endian.little);
    s(36, 'data');
    b.setUint32(40, data.length, Endian.little);
    final bytes = b.buffer.asUint8List();
    bytes.setRange(44, 44 + data.length, data);
    return bytes;
  }

  static double _ease(double x) => (1 - math.cos(math.pi * x.clamp(0.0, 1.0))) / 2;

  /// Nota recta (sin vibrato).
  static SynthDemo straight(int midi) => SynthDemo('Sin vibrato', 2.6, (t) => midi.toDouble());

  /// Vibrato natural: aparece despues del ataque, ~5,5 ondas/s, ±50 cents.
  static SynthDemo vibrato(int midi, {double rate = 5.5, double cents = 50}) => SynthDemo(
    'Con vibrato',
    2.6,
    (t) => midi + cents / 100 * _ease((t - 0.35) / 0.5) * math.sin(2 * math.pi * rate * t),
  );

  static SynthDemo glide(int from, int to, {double seconds = 2.2}) => SynthDemo(
    'Glissando',
    seconds,
    (t) => from + (to - from) * _ease((t - 0.25) / (seconds - 0.6)),
  );

  /// Ida y vuelta (sirena).
  static SynthDemo siren(int from, int to) => SynthDemo(
    'Sirena',
    3.2,
    (t) => from + (to - from) * math.sin(math.pi * (t / 3.2).clamp(0.0, 1.0)),
  );

  static SynthDemo dynamics(int midi, DynShape shape) => SynthDemo(
    switch (shape) {
      DynShape.cresc => 'Crescendo',
      DynShape.dim => 'Diminuendo',
      DynShape.messa => 'Messa di voce',
    },
    3.6,
    (t) => midi.toDouble(),
    ampAt: (t) {
      final x = t / 3.6;
      return switch (shape) {
        DynShape.cresc => 0.12 + 0.88 * x,
        DynShape.dim => 1 - 0.88 * x,
        DynShape.messa => 0.12 + 0.88 * math.sin(math.pi * x),
      };
    },
  );

  final _player = AudioPlayer()..setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());

  Future<void> play(SynthDemo d) async {
    try {
      await _player.stop();
      await _player.play(BytesSource(render(d)));
    } catch (_) {}
  }

  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {}
  }

  void dispose() => _player.dispose();
}
