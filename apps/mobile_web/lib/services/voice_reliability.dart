import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';

import 'voice_profile_store.dart';

/// Un motivo que suma o resta confianza.
class ReliabilityFactor {
  const ReliabilityFactor(this.label, {required this.ok, this.tip});
  final String label;
  final bool ok;

  /// Que hacer para mejorarlo.
  final String? tip;
}

class VoiceReliability {
  const VoiceReliability(this.score, this.factors);

  /// 0-100.
  final int score;
  final List<ReliabilityFactor> factors;

  /// 2 muy confiable, 1 bastante, 0 poco.
  int get level => score >= 75 ? 2 : (score >= 50 ? 1 : 0);
  String get label => const ['Poco confiable', 'Bastante confiable', 'Muy confiable'][level];
  List<String> get tips => [for (final f in factors) if (!f.ok && f.tip != null) f.tip!];
}

bool _sameFamily(VoiceType a, VoiceType b) => a == b;

/// Que tan confiable es el resultado: diferencia con el segundo tipo, si
/// fue cantado, si tus pruebas coinciden, si lo confirmaste, la calidad de
/// las notas y cuanto rango se midio. No inventa: solo usa lo medido.
VoiceReliability voiceReliability(
  VoiceClassification c, {
  required List<VoiceTake> history,
  VoiceType? confirmed,
  double? noteAccuracy,
  int? lowMidi,
  int? highMidi,
}) {
  final f = <ReliabilityFactor>[];
  var score = 0;

  final r = c.familyRanking;
  final margin = r.length > 1 ? r[0].$2 - r[1].$2 : 1.0;
  if (margin >= 0.45) {
    score += 30;
    f.add(const ReliabilityFactor('Diferencia clara con el tipo siguiente', ok: true));
  } else if (margin >= 0.2) {
    score += 18;
    f.add(const ReliabilityFactor('Diferencia moderada con el tipo siguiente', ok: true));
  } else {
    score += 5;
    f.add(const ReliabilityFactor(
      'Tu voz está cerca del límite entre dos tipos',
      ok: false,
      tip: 'Repetí la prueba cantada llegando a tu nota más grave y a tu más aguda cómodas.',
    ));
  }

  if (c.fromSinging) {
    score += 20;
    f.add(const ReliabilityFactor('Medido cantando (lo más preciso)', ok: true));
  } else {
    f.add(const ReliabilityFactor(
      'Solo con la voz hablada',
      ok: false,
      tip: 'Hacé la prueba cantada: hablando no se distinguen bien los tipos.',
    ));
  }

  final sung = [for (final h in history) if (h.fromSinging) h];
  if (sung.length >= 2) {
    final agree = sung.where((h) => _sameFamily(h.top, c.family)).length;
    if (agree == sung.length) {
      score += 25;
      f.add(ReliabilityFactor('Tus ${sung.length} pruebas cantadas coinciden', ok: true));
    } else if (agree * 3 >= sung.length * 2) {
      score += 14;
      f.add(ReliabilityFactor('$agree de ${sung.length} pruebas cantadas coinciden', ok: true));
    } else {
      f.add(ReliabilityFactor(
        'Solo $agree de ${sung.length} pruebas cantadas coinciden',
        ok: false,
        tip: 'Hacé las pruebas en un lugar silencioso, con la voz descansada y a la misma distancia del celular.',
      ));
    }
  } else if (c.fromSinging) {
    score += 5;
    f.add(const ReliabilityFactor(
      'Una sola prueba cantada',
      ok: false,
      tip: 'Repetí la prueba otro día: si coincide, el resultado queda confirmado.',
    ));
  }

  if (confirmed != null) {
    if (confirmed == c.family) {
      score += 20;
      f.add(const ReliabilityFactor('Coincide con el tipo que confirmaste', ok: true));
    } else {
      f.add(const ReliabilityFactor(
        'No coincide con el tipo que confirmaste',
        ok: false,
        tip: 'Si un profesor te clasificó, confiá en esa clasificación; la app puede equivocarse.',
      ));
    }
  }

  final acc = noteAccuracy;
  if (acc != null) {
    if (acc >= 72) {
      score += 10;
      f.add(const ReliabilityFactor('Notas claras y afinadas', ok: true));
    } else {
      f.add(const ReliabilityFactor(
        'Notas poco claras o inestables',
        ok: false,
        tip: 'Sostené cada nota estable y más cerca del micrófono, sin ruido de fondo.',
      ));
    }
  }

  if (lowMidi != null && highMidi != null) {
    final span = highMidi - lowMidi;
    if (span >= 15) {
      score += 10;
      f.add(ReliabilityFactor('Rango amplio medido ($span semitonos)', ok: true));
    } else {
      f.add(ReliabilityFactor(
        'Rango medido corto ($span semitonos)',
        ok: false,
        tip: 'Animate a bajar y subir un poco más (sin forzar): con más rango la clasificación es más precisa.',
      ));
    }
  }

  return VoiceReliability(score.clamp(0, 100), f);
}
