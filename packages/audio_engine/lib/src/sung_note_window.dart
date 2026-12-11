import 'live_pitch_tracker.dart';

/// Todo lo que se canto durante UNA nota de la cancion (modo karaoke en
/// tiempo real). La nota se juzga con el tramo completo, no con un
/// instante: la mediana recortada de todas las lecturas (sin el 15% de
/// cada extremo, que suele ser el ataque o el final que se cae).
class SungNoteWindow {
  SungNoteWindow({required this.targetMidi, required this.expectedReadings});

  final int targetMidi;

  /// Lecturas esperadas si se cantara toda la ventana (~43 por segundo).
  final double expectedReadings;

  final _midis = <double>[];

  /// Segundos desde el comienzo de la nota hasta la primera lectura.
  double? firstReadingAt;

  void add(double midi, double secondsIntoNote) {
    _midis.add(NoteJudge.foldToTarget(midi, targetMidi));
    firstReadingAt ??= secondsIntoNote;
  }

  /// Fraccion de la nota en la que se escucho voz afinable (0-1).
  double get coverage => expectedReadings <= 0 ? 0 : (_midis.length / expectedReadings).clamp(0.0, 1.0);

  /// Fraccion de las lecturas que cayeron a menos de [toleranceCents] de
  /// la nota: una nota con vibrato o un ataque largo puede tener la
  /// mediana algo corrida y aun asi estar casi toda afinada.
  double hitRatio({double toleranceCents = 35}) {
    if (_midis.isEmpty) return 0;
    final hits = _midis.where((m) => (m - targetMidi).abs() * 100 <= toleranceCents).length;
    return hits / _midis.length;
  }

  /// Nota cantada (MIDI con decimales), o null si casi no se canto.
  double? get sungMidi {
    if (_midis.length < 3 || coverage < 0.2) return null;
    final sorted = List<double>.from(_midis)..sort();
    final cut = (sorted.length * 0.15).floor();
    final core = sorted.sublist(cut, sorted.length - cut);
    final mid = core.length ~/ 2;
    return core.length.isOdd ? core[mid] : (core[mid - 1] + core[mid]) / 2;
  }
}
