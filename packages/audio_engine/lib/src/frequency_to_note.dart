import 'dart:math' as math;

/// Nota musical mas cercana a una frecuencia, con el desvio en cents.
class NoteMatch {
  const NoteMatch({required this.midiNote, required this.frequencyHz, required this.centsOff});

  /// Numero MIDI de la nota mas cercana (A4 = 69).
  final int midiNote;

  /// Frecuencia exacta detectada.
  final double frequencyHz;

  /// Desvio en cents respecto de la nota mas cercana. Negativo = grave,
  /// positivo = agudo. Rango tipico [-50, 50].
  final double centsOff;

  bool get isInTune => centsOff.abs() <= 10;
}

/// Convierte una frecuencia en Hz a la nota musical mas cercana (afinacion
/// estandar A4 = 440 Hz, temperamento igual).
class FrequencyToNote {
  const FrequencyToNote({this.referenceA4Hz = 440.0});

  final double referenceA4Hz;

  NoteMatch convert(double frequencyHz) {
    final midiFloat = 69 + 12 * (math.log(frequencyHz / referenceA4Hz) / math.ln2);
    final midiNote = midiFloat.round();
    final centsOff = (midiFloat - midiNote) * 100;
    return NoteMatch(midiNote: midiNote, frequencyHz: frequencyHz, centsOff: centsOff);
  }
}
