import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/voice_profile_store.dart';
import 'package:mobile_web/services/voice_reliability.dart';

VoiceClassification sung(List<(VoiceType, double)> ranking) => classifyVoice(
  isMale: true,
  notes: [for (var m = 40; m <= 64; m++) SungNote(midi: m, accuracy: 85, stability: 80)],
).copyWithRanking(ranking);

extension on VoiceClassification {
  VoiceClassification copyWithRanking(List<(VoiceType, double)> r) => VoiceClassification(
    family: r.first.$1,
    subtype: subtype,
    confidence: confidence,
    weight: weight,
    weightScore: weightScore,
    brightness: brightness,
    familyRanking: r,
    subtypeRanking: subtypeRanking,
    fromSinging: fromSinging,
    totalRange: totalRange,
    tessitura: tessitura,
    chest: chest,
  );
}

VoiceTake take(VoiceType t) => VoiceTake(ranking: {t: 0.8}, fromSinging: true, subtype: 'x');

void main() {
  test('pruebas cantadas que coinciden, margen claro y confirmado: muy confiable', () {
    final c = sung([(VoiceType.bajo, 0.85), (VoiceType.baritono, 0.12)]);
    final r = voiceReliability(c, history: [take(VoiceType.bajo), take(VoiceType.bajo), take(VoiceType.bajo)], confirmed: VoiceType.bajo, noteAccuracy: 85, lowMidi: 40, highMidi: 64);
    expect(r.level, 2);
    expect(r.tips, isEmpty);
  });

  test('una sola prueba al limite entre dos tipos: poco confiable y dice que hacer', () {
    final c = sung([(VoiceType.baritono, 0.48), (VoiceType.bajo, 0.42)]);
    final r = voiceReliability(c, history: [take(VoiceType.baritono)], noteAccuracy: 50, lowMidi: 45, highMidi: 55);
    expect(r.level, 0);
    expect(r.tips.length, greaterThanOrEqualTo(3));
  });

  test('pruebas que no coinciden bajan la confianza', () {
    final c = sung([(VoiceType.baritono, 0.7), (VoiceType.tenor, 0.2)]);
    final ok = voiceReliability(c, history: [take(VoiceType.baritono), take(VoiceType.baritono)]);
    final bad = voiceReliability(c, history: [take(VoiceType.baritono), take(VoiceType.tenor), take(VoiceType.bajo)]);
    expect(bad.score, lessThan(ok.score));
  });
}
