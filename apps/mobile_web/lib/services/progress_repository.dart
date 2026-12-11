import 'package:core_models/core_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class ProgressRepository {
  Future<ProgressSummary> fetchSummary(String userId);
}

/// Agrega estadisticas de progreso a partir de exercise_sessions y
/// song_attempts. Por ahora se calcula todo del lado del cliente sobre
/// las filas crudas; progress_snapshots (Etapa 3) queda listo para una
/// futura tarea programada que las precalcule si el volumen lo justifica.
class SupabaseProgressRepository implements ProgressRepository {
  SupabaseProgressRepository(this._client);
  final SupabaseClient _client;

  Future<List<ExerciseSession>> _fetchExerciseSessions(String userId) async {
    final rows = await _client.from('exercise_sessions').select().eq('user_id', userId).order('completed_at');
    return rows.map(ExerciseSession.fromJson).toList();
  }

  Future<List<SongAttempt>> _fetchSongAttempts(String userId) async {
    final rows = await _client.from('song_attempts').select().eq('user_id', userId).order('completed_at');
    return rows.map(SongAttempt.fromJson).toList();
  }

  @override
  Future<ProgressSummary> fetchSummary(String userId) async {
    final sessions = await _fetchExerciseSessions(userId);
    final attempts = await _fetchSongAttempts(userId);
    return computeProgressSummary(sessions, attempts);
  }
}

/// Logica de agregacion compartida por la implementacion real (sobre
/// filas de Supabase) y la de demo (sobre datos en memoria).
ProgressSummary computeProgressSummary(List<ExerciseSession> sessions, List<SongAttempt> attempts) {
  final completions = <_Completion>[
    for (final s in sessions)
      _Completion(s.completedAt, s.pitchAccuracy, s.stability ?? 0, s.durationSeconds, s.overallScore),
    for (final a in attempts)
      _Completion(
        a.completedAt,
        a.pitchAccuracy,
        a.stability ?? 0,
        a.durationSeconds,
        a.overallScore * 10, // song overallScore esta en /10, normalizamos a /100
      ),
  ]..sort((a, b) => a.completedAt.compareTo(b.completedAt));

  if (completions.isEmpty) {
    return ProgressSummary(
      avgPitchAccuracy: 0,
      avgStability: 0,
      practiceMinutes: 0,
      exercisesCompleted: sessions.length,
      songsCompleted: attempts.length,
      practiceDays: const {},
      streakDays: 0,
      totalXp: 0,
    );
  }

  final avgPitch = completions.map((c) => c.pitchAccuracy).reduce((a, b) => a + b) / completions.length;
  final avgStability = completions.map((c) => c.stability).reduce((a, b) => a + b) / completions.length;
  final totalSeconds = completions.map((c) => c.durationSeconds).reduce((a, b) => a + b);
  final totalXp = completions.map((c) => xpForScore(c.overallScore)).reduce((a, b) => a + b);

  final practiceDays = completions.map((c) => _dateOnly(c.completedAt)).toSet();

  return ProgressSummary(
    avgPitchAccuracy: avgPitch,
    avgStability: avgStability,
    practiceMinutes: totalSeconds ~/ 60,
    exercisesCompleted: sessions.length,
    songsCompleted: attempts.length,
    practiceDays: practiceDays,
    streakDays: _computeStreak(practiceDays),
    totalXp: totalXp,
  );
}

DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

int _computeStreak(Set<DateTime> practiceDays) {
  var streak = 0;
  var day = _dateOnly(DateTime.now());
  while (practiceDays.contains(day)) {
    streak++;
    day = day.subtract(const Duration(days: 1));
  }
  return streak;
}

class _Completion {
  _Completion(this.completedAt, this.pitchAccuracy, this.stability, this.durationSeconds, this.overallScore);
  final DateTime completedAt;
  final double pitchAccuracy;
  final double stability;
  final int durationSeconds;
  final double overallScore;
}

class ProgressSummary {
  const ProgressSummary({
    required this.avgPitchAccuracy,
    required this.avgStability,
    required this.practiceMinutes,
    required this.exercisesCompleted,
    required this.songsCompleted,
    required this.practiceDays,
    required this.streakDays,
    required this.totalXp,
  });

  final double avgPitchAccuracy;
  final double avgStability;
  final int practiceMinutes;
  final int exercisesCompleted;
  final int songsCompleted;
  final Set<DateTime> practiceDays;
  final int streakDays;
  final int totalXp;
}
