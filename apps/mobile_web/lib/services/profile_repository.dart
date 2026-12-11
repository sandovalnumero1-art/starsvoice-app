import 'package:core_models/core_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Acceso a los datos de perfil y entitlement del usuario actual.
abstract class ProfileRepository {
  Future<Profile> fetchProfile(String userId);
  Future<Entitlement> fetchEntitlement(String userId);
  Future<void> updateFullName(String userId, String fullName);

  /// Respuestas de las preguntas iniciales (sexo, edad, tiempo cantando).
  Future<void> saveSingerInfo(String userId, {required String gender, required int age, required String experience});
}

/// El profile y el entitlement 'free' se crean solos via trigger de DB
/// al registrarse (ver supabase/migrations), asi que ya existen para
/// cualquier usuario autenticado.
class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<Profile> fetchProfile(String userId) async {
    final row = await _client.from('profiles').select().eq('id', userId).single();
    return Profile.fromJson(row);
  }

  @override
  Future<Entitlement> fetchEntitlement(String userId) async {
    final row = await _client.from('entitlements').select().eq('user_id', userId).single();
    return Entitlement.fromJson(row);
  }

  @override
  Future<void> updateFullName(String userId, String fullName) async {
    await _client.from('profiles').update({'full_name': fullName}).eq('id', userId);
  }

  @override
  Future<void> saveSingerInfo(String userId, {required String gender, required int age, required String experience}) async {}
}
