import 'dart:math' as math;

import 'package:core_models/core_models.dart';

import 'preliminary_voice_type.dart';

/// Estima el tipo de voz a partir del PUNTO MEDIO del rango cantado
/// confirmado (aproximacion simple de la tesitura comoda). Mismos cortes
/// que la estimacion por habla, pero aplicados a la voz cantada real, que
/// es mas confiable que un puñado de segundos de habla.
VoiceType estimateVoiceTypeFromRange(int lowestMidi, int highestMidi) {
  final midpointMidi = (lowestMidi + highestMidi) / 2;
  final midpointHz = 440 * math.pow(2, (midpointMidi - 69) / 12);
  return estimatePreliminaryVoiceType(midpointHz.toDouble());
}
