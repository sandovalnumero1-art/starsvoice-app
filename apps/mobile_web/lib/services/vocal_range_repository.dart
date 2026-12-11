import 'package:core_models/core_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class VocalRangeRepository {
  Future<VocalRangeResult?> fetchLatest(String userId);

  Future<VocalRangeResult> save({required String userId, required int lowestNoteMidi, required int highestNoteMidi});
}

class SupabaseVocalRangeRepository implements VocalRangeRepository {
  SupabaseVocalRangeRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<VocalRangeResult?> fetchLatest(String userId) async {
    final rows = await _client
        .from('vocal_range_results')
        .select()
        .eq('user_id', userId)
        .order('tested_at', ascending: false)
        .limit(1);
    if (rows.isEmpty) return null;
    return VocalRangeResult.fromJson(rows.first);
  }

  @override
  Future<VocalRangeResult> save({
    required String userId,
    required int lowestNoteMidi,
    required int highestNoteMidi,
  }) async {
    final row = await _client
        .from('vocal_range_results')
        .insert({'user_id': userId, 'lowest_note_midi': lowestNoteMidi, 'highest_note_midi': highestNoteMidi})
        .select()
        .single();
    return VocalRangeResult.fromJson(row);
  }
}
