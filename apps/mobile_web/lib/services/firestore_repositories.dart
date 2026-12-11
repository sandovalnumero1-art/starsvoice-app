import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:core_models/core_models.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;

import 'exercise_repository.dart';
import 'profile_repository.dart';
import 'progress_repository.dart';
import 'song_repository.dart';
import 'vocal_range_repository.dart';
import 'voice_type_repository.dart';

/// Datos de cada usuario en Firestore (reglas en firestore.rules):
///
///   profiles/{uid}                     perfil (nombre, proveedor)
///   entitlements/{uid}                 plan Pro (lo escribe SOLO el backend)
///   users/{uid}/exercise_sessions/*    sesiones de ejercicios
///   users/{uid}/song_attempts/*        intentos de canciones
///   users/{uid}/vocal_range_results/*  pruebas de rango
///   users/{uid}/voice_type_estimates/* tipos de voz estimados
///
/// Los documentos usan las mismas claves que las tablas de antes (snake_case,
/// fechas ISO en UTC), asi los modelos de core_models los leen tal cual.
String _now() => DateTime.now().toUtc().toIso8601String();

CollectionReference<Map<String, dynamic>> _mine(FirebaseFirestore db, String userId, String name) =>
    db.collection('users').doc(userId).collection(name);

class FirestoreProfileRepository implements ProfileRepository {
  FirestoreProfileRepository(this._db, this._auth);
  final FirebaseFirestore _db;
  final fb.FirebaseAuth _auth;

  @override
  Future<Profile> fetchProfile(String userId) async {
    final ref = _db.collection('profiles').doc(userId);
    final snapshot = await ref.get();
    final existing = snapshot.data();
    // Sin doc, o doc incompleto (las preguntas iniciales lo crean antes con
    // solo "singer"): se completan los campos base sin pisar lo que haya.
    if (existing == null || existing['auth_provider'] == null || existing['created_at'] == null) {
      final user = _auth.currentUser;
      final google = user?.providerData.any((p) => p.providerId == 'google.com') ?? false;
      await ref.set({
        'id': userId,
        'full_name': existing?['full_name'] ?? user?.displayName,
        'avatar_url': existing?['avatar_url'] ?? user?.photoURL,
        'auth_provider': google ? 'google' : 'email',
        'settings': existing?['settings'] ?? <String, dynamic>{},
        'created_at': existing?['created_at'] ?? _now(),
        'updated_at': _now(),
      }, SetOptions(merge: true));
      return Profile.fromJson((await ref.get()).data()!);
    }
    return Profile.fromJson(existing);
  }

  @override
  Future<Entitlement> fetchEntitlement(String userId) async {
    try {
      final snapshot = await _db.collection('entitlements').doc(userId).get();
      final data = snapshot.data();
      if (data != null) {
        final entitlement = Entitlement.fromJson({'user_id': userId, ...data});
        final expired = entitlement.expiresAt != null && entitlement.expiresAt!.isBefore(DateTime.now());
        if (!expired) return entitlement;
      }
    } catch (_) {}
    return Entitlement(userId: userId, plan: Plan.free, updatedAt: DateTime.now());
  }

  @override
  Future<void> updateFullName(String userId, String fullName) async {
    await _db.collection('profiles').doc(userId).set({
      'full_name': fullName,
      'updated_at': _now(),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> saveSingerInfo(String userId, {required String gender, required int age, required String experience}) async {
    await _db.collection('profiles').doc(userId).set({
      'singer': {'gender': gender, 'age': age, 'experience': experience},
      'updated_at': _now(),
    }, SetOptions(merge: true));
  }
}

/// Los ejercicios y canciones vienen de la propia app (biblioteca local):
/// solo se guardan los resultados del usuario.
class FirestoreExerciseRepository implements ExerciseRepository {
  FirestoreExerciseRepository(this._db);
  final FirebaseFirestore _db;

  @override
  Future<List<Exercise>> fetchAll() async => const [];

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
    final doc = _mine(_db, userId, 'exercise_sessions').doc();
    await doc.set({
      'id': doc.id,
      'user_id': userId,
      'exercise_id': exerciseId,
      'pitch_accuracy': pitchAccuracy,
      'rhythm_accuracy': rhythmAccuracy,
      'stability': stability,
      'overall_score': overallScore,
      'duration_seconds': durationSeconds,
      'completed_at': _now(),
    });
  }
}

class FirestoreSongRepository implements SongRepository {
  FirestoreSongRepository(this._db);
  final FirebaseFirestore _db;

  @override
  Future<List<Song>> fetchAll() async => const [];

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
    final doc = _mine(_db, userId, 'song_attempts').doc();
    await doc.set({
      'id': doc.id,
      'user_id': userId,
      'song_id': songId,
      'pitch_accuracy': pitchAccuracy,
      'rhythm_accuracy': rhythmAccuracy,
      'stability': stability,
      'melodic_precision': melodicPrecision,
      'overall_score': overallScoreOutOfTen,
      'duration_seconds': durationSeconds,
      'completed_at': _now(),
    });
  }
}

class FirestoreVocalRangeRepository implements VocalRangeRepository {
  FirestoreVocalRangeRepository(this._db);
  final FirebaseFirestore _db;

  @override
  Future<VocalRangeResult?> fetchLatest(String userId) async {
    final query = await _mine(_db, userId, 'vocal_range_results').orderBy('tested_at', descending: true).limit(1).get();
    if (query.docs.isEmpty) return null;
    return VocalRangeResult.fromJson(query.docs.first.data());
  }

  @override
  Future<VocalRangeResult> save({
    required String userId,
    required int lowestNoteMidi,
    required int highestNoteMidi,
  }) async {
    final doc = _mine(_db, userId, 'vocal_range_results').doc();
    final data = {
      'id': doc.id,
      'user_id': userId,
      'lowest_note_midi': lowestNoteMidi,
      'highest_note_midi': highestNoteMidi,
      'tested_at': _now(),
    };
    await doc.set(data);
    return VocalRangeResult.fromJson(data);
  }
}

class FirestoreVoiceTypeRepository implements VoiceTypeRepository {
  FirestoreVoiceTypeRepository(this._db);
  final FirebaseFirestore _db;

  @override
  Future<VoiceTypeEstimate?> fetchLatest(String userId) async {
    final query = await _mine(
      _db,
      userId,
      'voice_type_estimates',
    ).orderBy('created_at', descending: true).limit(1).get();
    if (query.docs.isEmpty) return null;
    return VoiceTypeEstimate.fromJson(query.docs.first.data());
  }

  @override
  Future<List<VoiceTypeEstimate>> fetchRecent(String userId, {int limit = 60}) async {
    final query = await _mine(
      _db,
      userId,
      'voice_type_estimates',
    ).orderBy('created_at', descending: true).limit(limit).get();
    final out = <VoiceTypeEstimate>[];
    for (final d in query.docs) {
      try {
        out.add(VoiceTypeEstimate.fromJson(d.data()));
      } catch (_) {}
    }
    return out;
  }

  @override
  Future<VoiceTypeEstimate> save({
    required String userId,
    required VoiceType estimatedType,
    required EstimateBasis basis,
  }) async {
    final doc = _mine(_db, userId, 'voice_type_estimates').doc();
    final data = {
      'id': doc.id,
      'user_id': userId,
      'estimated_type': estimatedType.name,
      'basis': basisToJson(basis),
      'created_at': _now(),
    };
    await doc.set(data);
    return VoiceTypeEstimate.fromJson(data);
  }
}

class FirestoreProgressRepository implements ProgressRepository {
  FirestoreProgressRepository(this._db);
  final FirebaseFirestore _db;

  @override
  Future<ProgressSummary> fetchSummary(String userId) async {
    final sessions = await _mine(_db, userId, 'exercise_sessions').get();
    final attempts = await _mine(_db, userId, 'song_attempts').get();
    return computeProgressSummary(
      [for (final d in sessions.docs) ExerciseSession.fromJson(d.data())],
      [for (final d in attempts.docs) SongAttempt.fromJson(d.data())],
    );
  }
}
