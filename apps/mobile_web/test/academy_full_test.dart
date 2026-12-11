import 'package:audio_engine/audio_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/academy_catalog.dart';
import 'package:mobile_web/services/academy_log.dart';
import 'package:mobile_web/services/anatomy_3d.dart';
import 'package:mobile_web/services/exercise_library.dart';
import 'package:mobile_web/services/melody_session.dart';
import 'package:mobile_web/services/routine_builder.dart';
import 'package:mobile_web/services/technique_academy.dart';
import 'package:mobile_web/services/technique_analysis.dart';
import 'package:mobile_web/services/technique_progress_store.dart';
import 'package:mobile_web/services/vocal_teacher.dart';
import 'package:mobile_web/services/voice_synth.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('30 categorias; cada tecnica existe, esta en una categoria y tiene 3 niveles reales', () {
    expect(academyCategories.length, 31);
    final ids = TechniqueAcademy.techniques.map((t) => t.id).toList();
    expect(ids.toSet().length, ids.length, reason: 'ids repetidos');
    final inCats = <String>[];
    for (final c in academyCategories) {
      for (final id in c.techIds) {
        expect(TechniqueAcademy.byId(id), isNotNull, reason: '${c.id} -> $id');
        inCats.add(id);
      }
      expect(c.tool != null || c.techIds.isNotEmpty, isTrue, reason: c.id);
    }
    for (final t in TechniqueAcademy.techniques) {
      expect(inCats.where((x) => x == t.id).length, 1, reason: '${t.id} debe estar en una sola categoria');
      expect(t.levels.length, 3, reason: t.id);
      for (var l = 0; l < 3; l++) {
        expect(t.levels[l], isNotEmpty, reason: '${t.id} nivel $l');
        for (var i = 0; i < t.levels[l].length; i++) {
          final e = t.levels[l][i];
          final slug = TechniqueAcademy.slugFor(t.id, l, i);
          expect(TechniqueAcademy.lookup(slug)?.$3, same(e), reason: slug);
          if (e.guided) {
            expect(e.drill!.seconds, greaterThan(0));
            expect(ExerciseLibrary.academyExercise(slug), isNull);
          } else {
            expect(e.steps, isNotEmpty, reason: slug);
            expect(e.ms, greaterThan(150), reason: slug);
            expect(ExerciseLibrary.academyExercise(slug), isNotNull, reason: slug);
            if (e.accompany != null) expect(e.accompany!.length, e.steps.length, reason: slug);
          }
        }
      }
    }
    expect(TechniqueAcademy.techniques.length, greaterThanOrEqualTo(90));
  });

  test('las escalas respetan sus patrones', () {
    final m = TechniqueAcademy.byId('escalas_menores')!;
    expect(m.levels[0].first.steps.take(8), [0, 2, 3, 5, 7, 8, 10, 12]);
    expect(m.levels[1].first.steps.take(8), [0, 2, 3, 5, 7, 8, 11, 12]);
    expect(m.levels[2].first.steps.take(8), [0, 2, 3, 5, 7, 9, 11, 12]);
    expect(m.levels[2].first.steps.skip(7).take(8), [12, 10, 8, 7, 5, 3, 2, 0]);
    expect(TechniqueAcademy.byId('escalas_mayores')!.levels[1].first.steps.take(8), [0, 2, 4, 5, 7, 9, 11, 12]);
    final a = TechniqueAcademy.byId('arpegios')!;
    expect(a.levels[1].first.steps.take(5), [0, 4, 7, 10, 12]);
    expect(a.levels[2][0].steps.take(5), [0, 4, 7, 11, 12]);
    expect(a.levels[2][1].steps.take(5), [0, 3, 7, 10, 12]);
  });

  test('cada tecnica y ejercicio tiene una animacion 3D registrada', () {
    const pedidas = [
      'breathing_diaphragm', 'ribcage_expansion', 'airflow_control', 'vocal_folds_phonation', 'mouth_opening',
      'tongue_articulation', 'vowel_a', 'vowel_e', 'vowel_i', 'vowel_o', 'vowel_u', 'melisma_three_notes',
      'melisma_five_notes', 'melisma_advanced', 'vibrato_demonstration', 'glissando', 'legato', 'staccato',
      'chest_voice', 'head_voice', 'falsetto', 'mixed_voice', 'register_transition', 'belting', 'twang',
      'vocal_fry', 'distortion_education',
    ];
    for (final id in pedidas) {
      expect(Anim3DRegistry.spec(id), isNotNull, reason: id);
    }
    for (final t in TechniqueAcademy.techniques) {
      for (var l = 0; l < 3; l++) {
        final a = Anim3DRegistry.forExercise(t.id, l);
        expect(Anim3DRegistry.spec(a), isNotNull, reason: '${t.id} $l -> $a');
      }
    }
    expect(Anatomy3D.available, isFalse, reason: 'no hay modelos inventados');
    expect(Anatomy3D.modelAsset(AnatomyModel.male), 'assets/anatomy/male.glb');
  });

  test('rutinas de 10 a 60 min: estructura y duracion aproximada', () async {
    for (final m in routineMinutes) {
      for (final f in [RoutineFocus.afinacion, RoutineFocus.melismas, RoutineFocus.rnb]) {
        final r = await RoutineBuilder.build(m, f);
        expect(r.items, isNotEmpty);
        final blocks = r.items.map((i) => i.block).toSet().toList();
        expect(blocks.first, 'Preparación corporal');
        expect(blocks, contains('Técnica principal'));
        expect(r.secs, inInclusiveRange(m * 60 * 0.6, m * 60 * 1.3), reason: '$m min $f: ${r.secs}s');
        for (final i in r.items) {
          expect(i.exercise.guided ? i.sung == null : i.sung != null, isTrue, reason: i.tech.id);
        }
      }
    }
  });

  test('profesor: seguridad primero, tecnicas, que practicar y datos reales', () async {
    final pain = await VocalTeacher.answer('Me duele la garganta cuando canto');
    expect(pain.text, contains('pará'));
    expect(pain.techIds, isEmpty);

    final mel = await VocalTeacher.answer('¿Cómo hago un melisma?');
    expect(mel.techIds, ['melisma']);
    expect(mel.text, contains('Melismas'));

    final vib = await VocalTeacher.answer('¿Cómo puedo mejorar mi vibrato?');
    expect(vib.techIds, ['vibrato']);
    expect(vib.text, contains('mandíbula'));

    final what = await VocalTeacher.answer('¿Qué ejercicio me conviene practicar?');
    expect(what.techIds, isNotEmpty);
    expect(what.openRoutines, isTrue);

    final note = await VocalTeacher.answer('¿Por qué no alcanzo esta nota?');
    expect(note.techIds, contains('cabeza'));

    await TechniqueProgressStore.record('afinacion', 0, 64);
    await AcademyLog.add(PracticeEntry(at: DateTime.now(), tech: 'afinacion', secs: 40, score: 64, pitch: 70, rhythm: 60));
    final pitch = await VocalTeacher.answer('¿Cómo puedo mejorar mi afinación?');
    expect(pitch.text, contains('70%'));
  });

  test('correccion nota por nota con datos medidos', () {
    final segs = [
      for (var r = 0; r < 2; r++)
        for (var i = 0; i < 5; i++) MelodySegment(round: r * 2 + 1, index: i, midi: 60 + i, start: r * 5000.0 + i * 500, end: r * 5000.0 + i * 500 + 500),
    ];
    NoteAttemptResult n(int i, double? c, {double? lag}) => NoteAttemptResult(
      targetMidi: 60 + i,
      judgement: c == null ? NoteJudgement.missed : (c.abs() <= 35 ? NoteJudgement.correct : (c > 0 ? NoteJudgement.sharp : NoteJudgement.flat)),
      centsOff: c,
      timingOffsetMs: lag,
    );
    final results = [
      for (var r = 0; r < 2; r++) ...[n(0, 5), n(1, -38), n(2, 4), n(3, 2), n(4, 3)],
    ];
    final score = ExerciseScore(noteResults: results, pitchAccuracy: 80, rhythmAccuracy: 80, stability: 80, overallScore: 80, melodicPrecision: 80);
    final fb = melodyFeedback(segs, score, previous: 70);
    final texts = fb.map((e) => e.$1).toList();
    expect(texts, contains('Completaste las {n} notas del patrón en al menos una vuelta.'));
    final low = fb.firstWhere((e) => e.$1.contains('por debajo'));
    expect(low.$2['nota'], 'La segunda nota');
    expect(low.$2['lig'], 'ligeramente ');
    expect(texts, contains('Mejoraste tu precisión respecto del intento anterior (+{d} puntos).'));
  });

  test('nivel general: no se sube practicando una sola tecnica', () {
    final one = {'melisma': TechProgress(level: 2, scores: [95, 96])};
    expect(AcademyLog.tierOf(one).$1, 0);
    final many = {for (var i = 0; i < 15; i++) 't$i': TechProgress(level: 2, scores: [95, 96])};
    expect(AcademyLog.tierOf(many).$1, 4);
  });

  test('ejemplos sintetizados: WAV valido y vibrato que ondula', () {
    final v = VoiceSynth.vibrato(60);
    final wav = VoiceSynth.render(v);
    expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
    expect(wav.length, greaterThan(44 + 22050));
    final c = v.curve(200).skip(80).toList();
    expect(c.reduce((a, b) => a > b ? a : b) - c.reduce((a, b) => a < b ? a : b), greaterThan(0.8));
    final s = VoiceSynth.straight(60).curve(50);
    expect(s.toSet().length, 1);
  });
}
