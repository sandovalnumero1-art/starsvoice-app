import 'package:core_models/core_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/exercise_library.dart';
import 'package:mobile_web/services/song_recommender.dart';

void main() {
  test('cada tipo de voz tiene entre 12 y 20 temas validos', () {
    for (final voice in SongVoice.values) {
      final songs = SongRecommender.songsFor(voice);
      expect(songs.length, inInclusiveRange(12, 20), reason: voice.name);
      for (final s in songs) {
        expect(s.lowMidi, lessThan(s.highMidi), reason: s.title);
        expect(s.keyRoot, inInclusiveRange(0, 11), reason: s.title);
        expect(s.difficulty, inInclusiveRange(1, 3), reason: s.title);
      }
      expect({for (final s in songs) s.difficulty}.length, greaterThan(1), reason: voice.name);
    }
  });

  test('transporte: Mi mayor en tesitura Re3-Sol4 empieza en Re mayor (-2)', () {
    const song = RecommendedSong('X', 'Y', 4, false, 52, 69, 1, 'Pop');
    final fit = SongRecommender.fit(song, 50, 67);
    expect(fit.total, -2);
    expect(fit.keyShift, -2);
    expect(fit.octaves, 0);
    expect(SongRecommender.keyName(song.keyRoot, song.minor), 'Mi mayor');
    expect(SongRecommender.keyName(fit.newKeyRoot, song.minor), 'Re mayor');
    expect(fit.low, 50);
    expect(fit.high, 67);
  });

  test('transporte: minimo movimiento para entrar, 0 si ya entra', () {
    expect(SongRecommender.bestShift(55, 64, 50, 67), 0);
    expect(SongRecommender.bestShift(45, 57, 50, 67), 5);
    expect(SongRecommender.bestShift(60, 72, 50, 67), -5);
    // Mas amplia que la tesitura: se centra.
    expect(SongRecommender.bestShift(50, 74, 50, 67), -4);
  });

  test('transportes grandes se cantan en otra octava', () {
    expect(SongRecommender.splitShift(7), (7, 0));
    expect(SongRecommender.splitShift(12), (0, 1));
    expect(SongRecommender.splitShift(-12), (0, -1));
    expect(SongRecommender.splitShift(-10), (2, -1));
    expect(SongRecommender.splitShift(-19), (5, -2));
    // Un tema de soprano en voz de bajo: mismo resultado sonoro.
    const song = RecommendedSong('X', 'Y', 9, false, 60, 79, 1, 'Pop');
    final fit = SongRecommender.fit(song, 41, 60);
    expect(fit.keyShift + 12 * fit.octaves, fit.total);
    expect(fit.low, greaterThanOrEqualTo(41));
    expect(fit.high, lessThanOrEqualTo(60));
  });

  test('nombres de tono y nota en notacion Do-Re-Mi', () {
    expect(SongRecommender.keyName(10, false), 'Sib mayor');
    expect(SongRecommender.keyName(1, true), 'Do# menor');
    expect(SongRecommender.noteName(60), 'Do4');
    expect(SongRecommender.noteName(55), 'Sol3');
  });

  test('voz del repertorio desde el perfil guardado', () {
    expect(SongRecommender.voiceFor(VoiceType.tenor, 'Contratenor alto (altista)'), SongVoice.contratenor);
    expect(SongRecommender.voiceFor(VoiceType.baritono, 'Barítono lírico'), SongVoice.baritono);
    expect(SongRecommender.voiceFor(VoiceType.soprano), SongVoice.soprano);
  });

  test('biblioteca de ejercicios: slugs unicos y tecnica con instrucciones', () {
    final all = ExerciseLibrary.all();
    expect({for (final e in all) e.slug}.length, all.length);
    final withInfo = all.where((e) => ExerciseLibrary.info(e) != null).toList();
    expect(withInfo.length, greaterThanOrEqualTo(12));
    for (final e in withInfo) {
      expect(ExerciseLibrary.info(e)!.steps, isNotEmpty);
    }
    expect({for (final e in all) ExerciseLibrary.levelOf(e)}, ExerciseLevel.values.toSet());
  });
}
