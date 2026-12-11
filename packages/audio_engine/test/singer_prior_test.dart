import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:test/test.dart';

SungNote _n(int midi, {double accuracy = 85, double stability = 80}) =>
    SungNote(midi: midi, accuracy: accuracy, stability: stability);

void main() {
  group('pista de sexo declarado', () {
    test('tono ambiguo (150 Hz): el sexo decide la familia', () {
      final male = classifyVoice(speakingF0Hz: 150, isMale: true);
      final female = classifyVoice(speakingF0Hz: 150, isMale: false);
      expect(male.maleProbability, greaterThan(0.8));
      expect(female.maleProbability, lessThan(0.2));
      // Hombre medido solo hablando: siempre tentativo (datos reales).
      expect(male.tentative, isTrue);
      expect(female.tentative, isFalse);
    });

    test('el sexo declarado decide la familia aunque la voz suene del otro lado', () {
      final c = classifyVoice(speakingF0Hz: 100, formantDispersionHz: 980, isMale: false);
      expect(c.maleProbability, lessThan(0.05));
      expect([VoiceType.contralto, VoiceType.mezzosoprano, VoiceType.soprano], contains(c.family));
    });

    test('hombre que canta agudo: contratenor, nunca soprano', () {
      final notes = [for (var m = 55; m <= 81; m++) _n(m)];
      final c = classifyVoice(speakingF0Hz: 150, isMale: true, notes: notes);
      expect(c.family, isNot(VoiceType.soprano));
      expect(c.subtype, startsWith('Contratenor'));
      expect(c.subtype, 'Contratenor mezzo');
    });

    test('hombre con rango de tenor normal: tenor, no contratenor', () {
      final notes = [for (var m = 48; m <= 70; m++) _n(m)];
      final c = classifyVoice(speakingF0Hz: 130, isMale: true, notes: notes);
      expect(c.family, VoiceType.tenor);
      expect(c.subtype, isNot(startsWith('Contratenor')));
    });

    test('menor de 15: voz en cambio, menos confianza y aviso', () {
      final adult = classifyVoice(speakingF0Hz: 110, formantDispersionHz: 1000, isMale: true, age: 30);
      final teen = classifyVoice(speakingF0Hz: 110, formantDispersionHz: 1000, isMale: true, age: 13);
      expect(teen.confidence, lessThan(adult.confidence));
      expect(teen.note, contains('cambiando'));
    });
  });

  group('trustedNotes', () {
    test('descarta un extremo aislado y tembloroso (salto de octava, grito)', () {
      final notes = [_n(40, accuracy: 50, stability: 30), for (var m = 48; m <= 60; m++) _n(m)];
      final kept = trustedNotes(notes);
      expect(kept.first.midi, 48);
      expect(kept.length, 13);
    });

    test('un extremo aislado pero bien cantado se mantiene', () {
      final notes = [_n(40, accuracy: 80, stability: 75), for (var m = 48; m <= 60; m++) _n(m)];
      expect(trustedNotes(notes).first.midi, 40);
    });

    test('extremos desafinados se pelan hasta llegar a notas firmes', () {
      final notes = [for (var m = 48; m <= 60; m++) _n(m), _n(61, accuracy: 30), _n(62, accuracy: 20, stability: 10)];
      expect(trustedNotes(notes).last.midi, 60);
    });

    test('con dos notas o menos no descarta nada', () {
      final notes = [_n(48, accuracy: 10, stability: 5), _n(60)];
      expect(trustedNotes(notes).length, 2);
      expect(VoiceType.values.length, 6);
    });
  });
  group('color de la voz', () {
    test('misma F0 y rango: tracto largo (voz oscura) baja de familia, tracto corto sube', () {
      final notes = [for (var m = 45; m <= 67; m++) _n(m)];
      final dark = classifyVoice(speakingF0Hz: 118, formantDispersionHz: 950, isMale: true, notes: notes);
      final bright = classifyVoice(speakingF0Hz: 118, formantDispersionHz: 1060, isMale: true, notes: notes);
      double p(VoiceClassification c, VoiceType t) => c.familyRanking.firstWhere((e) => e.$1 == t).$2;
      expect(p(dark, VoiceType.bajo), greaterThan(p(bright, VoiceType.bajo)));
      expect(p(bright, VoiceType.tenor), greaterThan(p(dark, VoiceType.tenor)));
    });
  });
  group('voz fingida', () {
    test('hombre de tracto largo que habla agudo a proposito: sigue siendo grave', () {
      final c = classifyVoice(speakingF0Hz: 190, formantDispersionHz: 965, isMale: true);
      expect(c.forcedVoice, isTrue);
      expect([VoiceType.bajo, VoiceType.baritono], contains(c.family));
      expect(c.note, contains('más agudo'));
    });

    test('mujer de tracto corto que habla grave a proposito: sigue siendo aguda', () {
      final c = classifyVoice(speakingF0Hz: 125, formantDispersionHz: 1190, isMale: false);
      expect(c.forcedVoice, isTrue);
      expect([VoiceType.mezzosoprano, VoiceType.soprano], contains(c.family));
      expect(c.note, contains('más grave'));
    });

    test('voz natural: no se marca como forzada', () {
      final c = classifyVoice(speakingF0Hz: 131, formantDispersionHz: 1040, isMale: true);
      expect(c.forcedVoice, isFalse);
      expect(c.family, VoiceType.tenor);
    });
  });
  group('verificacion cruzada', () {
    test('habla muy aguda pero canta grave: la voz hablada se impostó', () {
      final notes = [for (var m = 40; m <= 62; m++) _n(m)];
      final c = classifyVoice(speakingF0Hz: 200, isMale: true, notes: notes);
      expect(c.forcedVoice, isTrue);
      expect([VoiceType.bajo, VoiceType.baritono], contains(c.family));
    });

    test('habla y canto coherentes: no se marca', () {
      final notes = [for (var m = 43; m <= 66; m++) _n(m)];
      final c = classifyVoice(speakingF0Hz: 110, isMale: true, notes: notes);
      expect(c.forcedVoice, isFalse);
    });

    test('voz que cambio durante la grabacion: se marca impostada', () {
      final c = classifyVoice(speakingF0Hz: 120, formantDispersionHz: 1000, isMale: true, voiceInconsistent: true);
      expect(c.forcedVoice, isTrue);
    });
  });
}
