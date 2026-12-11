import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/exercise_feedback.dart';
import 'package:mobile_web/services/exercise_library.dart';
import 'package:audio_engine/audio_engine.dart';

void main() {
  test('todos los ejercicios tienen objetivo y pasos', () {
    for (final e in ExerciseLibrary.all()) {
      expect(ExerciseLibrary.info(e), isNotNull, reason: e.slug);
    }
  });

  test('la rutina trae 5 ejercicios distintos del nivel pedido', () {
    for (final level in ExerciseLevel.values) {
      final r = ExerciseLibrary.routine(level, DateTime(2026, 11, 13));
      expect(r.length, 5, reason: level.name);
      expect(r.map((e) => e.slug).toSet().length, 5);
      expect(r.every((e) => ExerciseLibrary.levelOf(e) == level), isTrue, reason: level.name);
    }
  });

  test('el ejercicio del dia respeta el nivel y cambia de dia', () {
    final all = ExerciseLibrary.all();
    final a = ExerciseLibrary.todayPick(all, ExerciseLevel.avanzado, DateTime(2026, 11, 13))!;
    final b = ExerciseLibrary.todayPick(all, ExerciseLevel.avanzado, DateTime(2026, 11, 14))!;
    expect(ExerciseLibrary.levelOf(a), ExerciseLevel.avanzado);
    expect(a.slug == b.slug, isFalse);
  });

  test('consejos: calado en los agudos', () {
    final engine = PitchExerciseEngine();
    final results = [
      for (final (m, hz) in [(60, 261.6), (62, 293.7), (64, 329.6), (65, 340.0), (67, 380.0), (69, 425.0)])
        engine.judgeNote(targetMidi: m, detectedHz: hz, timingOffsetMs: 100),
    ];
    final tips = exerciseInsights(engine.score(results));
    expect(tips.any((t) => t.contains('debajo')), isTrue);
    expect(tips.any((t) => t.contains('agudas')), isTrue);
    expect(tips.length, lessThanOrEqualTo(3));
  });
}
