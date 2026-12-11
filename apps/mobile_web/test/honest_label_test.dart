import 'package:core_models/core_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/voice_profile_store.dart';

void main() {
  test('dos familias cerca: la familia mas probable, sin subtipo', () {
    final l = honestVoiceLabel(
      family: VoiceType.baritono,
      subtype: 'Barítono lírico',
      confidence: 0.5,
      fromSinging: true,
      second: VoiceType.tenor,
      topProb: 0.52,
      secondProb: 0.4,
    );
    expect(l, 'Barítono lírico');
  });

  test('hombre solo hablando: un solo tipo (la familia)', () {
    final l = honestVoiceLabel(
      family: VoiceType.tenor,
      subtype: 'Tenor ligero (leggiero)',
      confidence: 0.7,
      fromSinging: false,
      second: VoiceType.baritono,
      topProb: 0.8,
      secondProb: 0.15,
    );
    expect(l, 'Tenor ligero (leggiero)');
  });

  test('prueba cantada y confianza alta: el subtipo', () {
    final l = honestVoiceLabel(
      family: VoiceType.tenor,
      subtype: 'Tenor lírico',
      confidence: 0.75,
      fromSinging: true,
      second: VoiceType.baritono,
      topProb: 0.8,
      secondProb: 0.12,
    );
    expect(l, 'Tenor lírico');
  });
  test('mujer solo hablando: la familia, sin subtipo', () {
    final l = honestVoiceLabel(
      family: VoiceType.soprano,
      subtype: 'Soprano lírica',
      confidence: 0.7,
      fromSinging: false,
      second: VoiceType.mezzosoprano,
      topProb: 0.75,
      secondProb: 0.2,
    );
    expect(l, 'Soprano lírica');
  });
}
