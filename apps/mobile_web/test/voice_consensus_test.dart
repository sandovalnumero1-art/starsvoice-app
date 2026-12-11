import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/voice_profile_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

VoiceTake take(Map<VoiceType, double> r, {bool sung = true, String sub = 'x'}) =>
    VoiceTake(ranking: r, fromSinging: sung, subtype: sub);

void main() {
  test('una toma floja no da vuelta un tipo que salio claro antes', () {
    final c = voiceConsensus([
      take({VoiceType.bajo: 0.7, VoiceType.baritono: 0.3}),
      take({VoiceType.bajo: 0.65, VoiceType.baritono: 0.35}),
      take({VoiceType.baritono: 0.55, VoiceType.bajo: 0.45}),
    ]);
    expect(c.first.$1, VoiceType.bajo);
  });

  test('una prueba hablada pesa menos que una cantada', () {
    final c = voiceConsensus([
      take({VoiceType.bajo: 0.6, VoiceType.baritono: 0.4}),
      take({VoiceType.baritono: 0.8, VoiceType.bajo: 0.2}, sung: false),
    ]);
    expect(c.first.$1, VoiceType.bajo);
  });

  test('el tipo confirmado por la persona pesa fuerte', () {
    final c = voiceConsensus([
      take({VoiceType.baritono: 0.6, VoiceType.bajo: 0.4}),
      take({VoiceType.baritono: 0.6, VoiceType.bajo: 0.4}),
    ], confirmed: VoiceType.bajo);
    expect(c.first.$1, VoiceType.bajo);
  });

  test('si todas las pruebas coinciden en otro tipo, cambia', () {
    final c = voiceConsensus([
      take({VoiceType.bajo: 0.6, VoiceType.baritono: 0.4}),
      take({VoiceType.baritono: 0.8, VoiceType.bajo: 0.2}),
      take({VoiceType.baritono: 0.8, VoiceType.bajo: 0.2}),
    ]);
    expect(c.first.$1, VoiceType.baritono);
  });

  test('confirmar en "¿Acertó?" actualiza el perfil guardado', () async {
    SharedPreferences.setMockInitialValues({
      'voice_history_v1':
          '[{"r":{"bajo":0.6,"baritono":0.4},"s":true,"sub":"Bajo cantante"},'
          '{"r":{"baritono":0.6,"bajo":0.4},"s":true,"sub":"Barítono ligero"}]',
    });
    await VoiceProfileStore.confirm(VoiceType.bajo);
    final p = await VoiceProfileStore.load();
    expect(p!.family, VoiceType.bajo);
    expect(p.subtype, 'Bajo cantante');
    expect(p.fromSinging, isTrue);
  });

  test('muchas pruebas habladas no borran ni dan vuelta las cantadas', () async {
    SharedPreferences.setMockInitialValues({});
    VoiceClassification sungBass() => classifyVoice(isMale: true, speakingF0Hz: 98, notes: [
      for (var m = 40; m <= 64; m++) SungNote(midi: m, accuracy: 85, stability: 80),
    ]);
    for (var i = 0; i < 5; i++) {
      await VoiceProfileStore.save(sungBass());
    }
    // Como el usuario real: 8 pruebas habladas que estiman baritono.
    for (var i = 0; i < 8; i++) {
      await VoiceProfileStore.save(classifyVoice(isMale: true, speakingF0Hz: 112));
    }
    final p = await VoiceProfileStore.load();
    expect(p!.family, VoiceType.bajo);
    expect(p.fromSinging, isTrue);
    final h = await VoiceProfileStore.history();
    expect(h.where((t) => t.fromSinging).length, 5);
    expect(h.where((t) => !t.fromSinging).length, 4);
  });

  test('recupera de la nube las pruebas cantadas que se habian perdido', () async {
    SharedPreferences.setMockInitialValues({});
    for (var i = 0; i < 6; i++) {
      await VoiceProfileStore.save(classifyVoice(isMale: true, speakingF0Hz: 112));
    }
    expect((await VoiceProfileStore.load())!.family, VoiceType.baritono);
    VoiceTypeEstimate e(VoiceType t, EstimateBasis b, int day) =>
        VoiceTypeEstimate(id: '', userId: 'u', estimatedType: t, basis: b, createdAt: DateTime(2026, 11, day));
    await VoiceProfileStore.restoreSung([
      e(VoiceType.baritono, EstimateBasis.habla, 28),
      e(VoiceType.bajo, EstimateBasis.combinado, 27),
      e(VoiceType.bajo, EstimateBasis.combinado, 22),
      e(VoiceType.bajo, EstimateBasis.combinado, 21),
      e(VoiceType.tenor, EstimateBasis.combinado, 20),
    ]);
    final p = await VoiceProfileStore.load();
    expect(p!.family, VoiceType.bajo);
    expect(p.fromSinging, isTrue);
    expect(await VoiceProfileStore.restoreDone(), isTrue);
  });
}
