import 'package:core_models/core_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract class VoiceTypeRepository {
  Future<VoiceTypeEstimate?> fetchLatest(String userId);

  /// Las ultimas estimaciones (la mas nueva primero).
  Future<List<VoiceTypeEstimate>> fetchRecent(String userId, {int limit = 60});

  Future<VoiceTypeEstimate> save({
    required String userId,
    required VoiceType estimatedType,
    required EstimateBasis basis,
  });
}

String basisToJson(EstimateBasis basis) => switch (basis) {
  EstimateBasis.habla => 'habla',
  EstimateBasis.rangoCantado => 'rango_cantado',
  EstimateBasis.combinado => 'combinado',
};

class SupabaseVoiceTypeRepository implements VoiceTypeRepository {
  SupabaseVoiceTypeRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<VoiceTypeEstimate?> fetchLatest(String userId) async {
    final rows = await _client
        .from('voice_type_estimates')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(1);
    if (rows.isEmpty) return null;
    return VoiceTypeEstimate.fromJson(rows.first);
  }

  @override
  Future<List<VoiceTypeEstimate>> fetchRecent(String userId, {int limit = 60}) async {
    final rows = await _client
        .from('voice_type_estimates')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit);
    return [for (final r in rows) VoiceTypeEstimate.fromJson(r)];
  }

  @override
  Future<VoiceTypeEstimate> save({
    required String userId,
    required VoiceType estimatedType,
    required EstimateBasis basis,
  }) async {
    final row = await _client
        .from('voice_type_estimates')
        .insert({'user_id': userId, 'estimated_type': estimatedType.name, 'basis': basisToJson(basis)})
        .select()
        .single();
    return VoiceTypeEstimate.fromJson(row);
  }
}
