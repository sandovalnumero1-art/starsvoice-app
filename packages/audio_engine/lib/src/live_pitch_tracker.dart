import 'dart:math' as math;
import 'dart:typed_data';

import 'pitch_detector.dart';

/// Una lectura de afinacion en vivo.
class PitchReading {
  const PitchReading({required this.midi, required this.clarity, required this.rms, this.seconds = 0});

  /// Nota MIDI con decimales (60.25 = Do4 un cuarto de semitono arriba).
  final double midi;
  final double clarity;
  final double rms;

  /// Segundos de audio procesados por el tracker (desde el ultimo reset)
  /// al final de la ventana de esta lectura. Sirve para medir cuanto se
  /// sostuvo una nota aunque haya huecos sin lectura.
  final double seconds;

  double get frequencyHz => midiToHz(midi);
}

double midiToHz(double midi) => 440 * math.pow(2, (midi - 69) / 12).toDouble();

double hzToMidi(double hz) => 69 + 12 * math.log(hz / 440) / math.ln2;

/// Seguimiento de la afinacion para cantar en vivo, mas preciso que llamar
/// al detector a mano:
/// - ventanas solapadas (una lectura cada ~12 ms);
/// - rango de busqueda acotado a las notas de la cancion (+-15 semitonos),
///   lo que evita la mayoria de los errores de octava;
/// - audio a la mitad de muestras (voz hasta ~1.4 kHz no lo necesita):
///   4 veces menos calculo, se puede hacer en cada ventana sin trabar;
/// - saltos de octava sueltos plegados y mediana de las ultimas 5
///   lecturas para que la linea no tiemble.
class LivePitchTracker {
  LivePitchTracker({
    required this.sampleRate,
    double minHz = 65,
    double maxHz = 1100,
    this.windowSize = 2048,
    this.hop = 512,
    this.minClarity = 0.55,
    double? lowPassHz,
  }) : // Con el detector por FFT ya no hace falta bajar la calidad del audio
       // para ahorrar calculo: se analiza completo (mas preciso).
       _decimate = 1,
       _detector = PitchDetector(threshold: 0.15, minFrequencyHz: minHz, maxFrequencyHz: maxHz, lowPassHz: lowPassHz);

  /// Para la prueba de rango vocal (notas extremas): busca de ~58 Hz
  /// (Si♭1) a 1500 Hz (Fa#6), con ventana de ~90 ms para que entren 5
  /// periodos de la nota mas grave (YIN necesita al menos 2-3) y una
  /// lectura cada ~23 ms, mas que suficiente para medir cuanto se sostiene.
  /// Pasa-bajos a 3,5 kHz: sin el, las notas agudas con muchos armonicos
  /// se detectaban una octava abajo.
  factory LivePitchTracker.forVocalRange({required int sampleRate}) {
    var window = 1024;
    while (window < sampleRate * 0.085) {
      window <<= 1;
    }
    return LivePitchTracker(
      sampleRate: sampleRate,
      minHz: 58,
      maxHz: 1500,
      windowSize: window,
      hop: window ~/ 4,
      minClarity: 0.6,
      lowPassHz: 3500,
    );
  }

  /// Acota la busqueda a las notas que se van a cantar (+-15 semitonos:
  /// alcanza para quien canta una octava abajo o arriba).
  factory LivePitchTracker.forNotes(Iterable<int> midis, {required int sampleRate}) {
    final lo = midis.reduce(math.min) - 15;
    final hi = midis.reduce(math.max) + 15;
    return LivePitchTracker(
      sampleRate: sampleRate,
      minHz: midiToHz(lo.toDouble()).clamp(55.0, 400.0),
      maxHz: midiToHz(hi.toDouble()).clamp(300.0, 1400.0),
    );
  }

  final int sampleRate;
  final int windowSize;
  final int hop;
  final double minClarity;
  final int _decimate;

  /// Lecturas por segundo mientras se canta.
  double get readingsPerSecond => sampleRate / hop;
  final PitchDetector _detector;

  final _pending = <double>[];

  /// Ruido de fondo estimado (RMS): baja rapido al silencio y sube muy
  /// lento, asi un ruido constante (ventilador, TV, el piano de fondo) no
  /// se dibuja como si fuera voz.
  double _noiseFloor = 0.004;
  final _recent = <double>[];
  double? _last;
  int _misses = 0;
  int _windows = 0;

  /// Segundos de audio analizados desde el ultimo [reset].
  double get secondsProcessed => _windows == 0 ? 0 : ((_windows - 1) * hop + windowSize) / sampleRate;

  /// Ultima afinacion estable, o null si hay silencio / no se entiende.
  double? get current => _last;

  List<PitchReading> add(Float32List chunk) {
    _pending.addAll(chunk);
    final readings = <PitchReading>[];
    while (_pending.length >= windowSize) {
      final n = windowSize ~/ _decimate;
      final window = Float32List(n);
      var sumSquares = 0.0;
      for (var i = 0; i < n; i++) {
        var v = 0.0;
        for (var k = 0; k < _decimate; k++) {
          v += _pending[i * _decimate + k];
        }
        v /= _decimate;
        window[i] = v;
        sumSquares += v * v;
      }
      _pending.removeRange(0, hop);
      _windows++;

      final rms = math.sqrt(sumSquares / n);
      // Filtro de ruido suave: con el celular lejos (grabandote) la voz llega
      // baja, y un filtro exigente la descartaba como si fuera ruido.
      _noiseFloor = rms < _noiseFloor ? rms : math.min(0.006, _noiseFloor + (rms - _noiseFloor) * 0.0006);
      final gate = math.max(0.0012, _noiseFloor * 1.5);
      final pitch = rms < gate ? null : _detector.detect(window, sampleRate ~/ _decimate);
      if (pitch == null || pitch.clarity < minClarity) {
        // ~45 ms seguidos sin tono claro = no esta cantando.
        if (++_misses >= 4) {
          _last = null;
          _recent.clear();
        }
        continue;
      }
      _misses = 0;

      var midi = hzToMidi(pitch.frequencyHz);
      final last = _last;
      if (last != null) {
        if ((midi - last - 12).abs() < 1.2) midi -= 12;
        if ((midi - last + 12).abs() < 1.2) midi += 12;
      }
      _recent.add(midi);
      // Mediana de 3 lecturas (~35 ms): quita saltos sueltos sin retrasar.
      if (_recent.length > 3) _recent.removeAt(0);
      final smoothed = _median(_recent);
      _last = smoothed;
      readings.add(PitchReading(midi: smoothed, clarity: pitch.clarity, rms: rms, seconds: secondsProcessed));
    }
    return readings;
  }

  void reset() {
    _pending.clear();
    _recent.clear();
    _last = null;
    _misses = 0;
    _windows = 0;
  }
}

/// Decide que nota canto el usuario para un objetivo, sin quedarse con el
/// primer instante (que suele ser el "enganche" desafinado del ataque):
/// espera un tramo estable de varias lecturas seguidas dentro de un margen
/// y usa su mediana. Si el usuario canta la nota en otra octava (p.ej. un
/// hombre cantando una melodia aguda una octava abajo) cuenta como esa nota.
class NoteJudge {
  NoteJudge({required this.targetMidi, this.minFrames = 5, this.spreadCents = 40});

  final int targetMidi;
  final int minFrames;
  final double spreadCents;

  final _run = <double>[];
  var _best = <double>[];

  /// Lleva [midi] a la octava del objetivo si esta a una o dos octavas
  /// justas de distancia.
  static double foldToTarget(double midi, int target) {
    final k = ((target - midi) / 12).round();
    if (k == 0 || k.abs() > 2) return midi;
    final folded = midi + 12 * k;
    return (folded - target).abs() <= 1.5 ? folded : midi;
  }

  /// Suma una lectura. Devuelve la nota cantada (MIDI) cuando ya hay un
  /// tramo estable; null mientras tanto.
  double? add(double midi) {
    final m = foldToTarget(midi, targetMidi);
    if (_run.isNotEmpty && (m - _median(_run)).abs() * 100 > spreadCents) {
      _run.clear();
    }
    _run.add(m);
    if (_run.length > _best.length) _best = List.of(_run);
    return _run.length >= minFrames ? _median(_run) : null;
  }

  /// Al agotarse el tiempo: el tramo estable mas largo que hubo (al menos
  /// 2 lecturas), o null si no se canto nada.
  double? get bestMidi => _best.length >= 2 ? _median(_best) : null;
}

double _median(List<double> values) {
  final sorted = List<double>.from(values)..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
}
