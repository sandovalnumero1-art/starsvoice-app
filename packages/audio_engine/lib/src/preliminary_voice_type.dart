import 'package:core_models/core_models.dart';

/// Cortes de frecuencia fundamental (Hz) entre bajo/baritono/tenor/
/// contralto/mezzosoprano/soprano. Los rangos de tenor y contralto se
/// superponen en la realidad; esto es deliberadamente aproximado.
const _f0Thresholds = [90.0, 115.0, 145.0, 175.0, 210.0];

/// Cortes del espaciado F2-F1 (Hz), que se correlaciona con el largo del
/// tracto vocal: tractos mas cortos (voces tipicamente mas agudas/claras)
/// dan formantes mas separados. Valores de referencia aproximados de
/// foneticaacustica, no una medicion clinica.
const _formantSpacingThresholds = [780.0, 880.0, 980.0, 1100.0, 1250.0];

int _bucketFor(double value, List<double> thresholds) {
  for (var i = 0; i < thresholds.length; i++) {
    if (value < thresholds[i]) return i;
  }
  return thresholds.length;
}

/// Estima el tipo de voz a partir de la frecuencia fundamental promedio
/// del HABLA y, si estan disponibles, del primer y segundo formante
/// (resonancias del tracto vocal, ver [FormantAnalyzer]). El tono pesa
/// mas (60%) porque es la señal mas directa; el timbre (formantes) suma
/// 40% y ayuda a distinguir voces con un F0 parecido pero un tracto vocal
/// de largo distinto (p.ej. un tenor "claro" vs. un baritono "oscuro"
/// hablando en el mismo rango de tono).
///
/// Esto NO reemplaza la prueba de rango cantado (Etapa 10) que ajusta la
/// estimacion final (Etapa 11).
VoiceType estimatePreliminaryVoiceType(double meanFrequencyHz, {double? formant1Hz, double? formant2Hz}) {
  final f0Bucket = _bucketFor(meanFrequencyHz, _f0Thresholds);

  if (formant1Hz == null || formant2Hz == null || formant2Hz <= formant1Hz) {
    return VoiceType.values[f0Bucket];
  }

  final spacingBucket = _bucketFor(formant2Hz - formant1Hz, _formantSpacingThresholds);
  final combined = (f0Bucket * 0.6 + spacingBucket * 0.4).round().clamp(0, VoiceType.values.length - 1);
  return VoiceType.values[combined];
}
