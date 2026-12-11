import 'package:core_models/core_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class SongRepository {
  Future<List<Song>> fetchAll();

  Future<void> saveAttempt({
    required String userId,
    required String songId,
    required double pitchAccuracy,
    required double rhythmAccuracy,
    required double stability,
    required double melodicPrecision,
    required double overallScoreOutOfTen,
    required int durationSeconds,
  });
}

class SupabaseSongRepository implements SongRepository {
  SupabaseSongRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<List<Song>> fetchAll() async {
    final rows = await _client.from('songs').select().order('difficulty');
    return rows.map(Song.fromJson).toList();
  }

  @override
  Future<void> saveAttempt({
    required String userId,
    required String songId,
    required double pitchAccuracy,
    required double rhythmAccuracy,
    required double stability,
    required double melodicPrecision,
    required double overallScoreOutOfTen,
    required int durationSeconds,
  }) async {
    await _client.from('song_attempts').insert({
      'user_id': userId,
      'song_id': songId,
      'pitch_accuracy': pitchAccuracy,
      'rhythm_accuracy': rhythmAccuracy,
      'stability': stability,
      'melodic_precision': melodicPrecision,
      'overall_score': overallScoreOutOfTen,
      'duration_seconds': durationSeconds,
    });
  }
}
