import 'package:core_models/core_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/coach.dart';
import 'package:mobile_web/services/exercise_library.dart';
import 'package:mobile_web/services/local_song_store.dart';

void main() {
  test('afinacion baja y rango corto: prioriza afinacion y ampliar rango', () {
    final plan = VocalCoach.build(
      family: VoiceType.baritono,
      subtype: 'Barítono ligero',
      tessituraLow: 48,
      tessituraHigh: 60,
      rangeLow: 45,
      rangeHigh: 57,
      accuracy: 62,
      stability: 80,
      sessions: 12,
      songs: LocalSongStore.bundled(),
    );
    expect(plan.tips.first.priority, 3);
    expect(plan.tips.first.title, contains('Afinación'));
    expect(plan.tips.any((t) => t.title.contains('Agudos')), isTrue);
    expect(plan.tips.any((t) => t.title.contains('rango')), isTrue);
    // Todos los ejercicios sugeridos existen en la biblioteca.
    final slugs = {for (final e in ExerciseLibrary.all()) e.slug};
    for (final tip in plan.tips) {
      expect(slugs.containsAll(tip.exerciseSlugs), isTrue, reason: tip.title);
      if (!tip.title.contains('Constancia')) expect(tip.exerciseSlugs, isNotEmpty, reason: tip.title);
    }
    expect(plan.songsInApp, isNotEmpty);
    expect(plan.songIdeas, hasLength(4));
    expect(plan.week, hasLength(7));
  });

  test('sin datos todavia: pide conocer la voz primero', () {
    final plan = VocalCoach.build();
    expect(plan.headline, contains('conocer tu voz'));
    expect(plan.diagnosis.first, contains('Descubrí tu voz'));
  });
}
