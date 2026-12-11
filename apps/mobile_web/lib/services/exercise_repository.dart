import 'package:core_models/core_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class ExerciseRepository {
  Future<List<Exercise>> fetchAll();

  Future<void> saveSession({
    required String userId,
    required String exerciseId,
    required double pitchAccuracy,
    required double rhythmAccuracy,
    required double stability,
    required double overallScore,
    required int durationSeconds,
  });
}

class SupabaseExerciseRepository implements ExerciseRepository {
  SupabaseExerciseRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Exercise>> fetchAll() async {
    final rows = await _client.from('exercises').select().order('difficulty');
    return rows.map(Exercise.fromJson).toList();
  }

  @override
  Future<void> saveSession({
    required String userId,
    required String exerciseId,
    required double pitchAccuracy,
    required double rhythmAccuracy,
    required double stability,
    required double overallScore,
    required int durationSeconds,
  }) async {
    await _client.from('exercise_sessions').insert({
      'user_id': userId,
      'exercise_id': exerciseId,
      'pitch_accuracy': pitchAccuracy,
      'rhythm_accuracy': rhythmAccuracy,
      'stability': stability,
      'overall_score': overallScore,
      'duration_seconds': durationSeconds,
    });
  }
}
