import 'package:core_models/core_models.dart';

import '../exercise_repository.dart';
import '../profile_repository.dart';
import '../progress_repository.dart';
import '../song_repository.dart';
import '../vocal_range_repository.dart';
import '../voice_type_repository.dart';
import 'demo_data_store.dart';

class DemoProfileRepository implements ProfileRepository {
  final _store = DemoDataStore.instance;

  @override
  Future<Profile> fetchProfile(String userId) async => _store.profile;

  @override
  Future<Entitlement> fetchEntitlement(String userId) async => _store.entitlement;

  @override
  Future<void> updateFullName(String userId, String fullName) async {}

  @override
  Future<void> saveSingerInfo(String userId, {required String gender, required int age, required String experience}) async {}
}

class DemoExerciseRepository implements ExerciseRepository {
  final _store = DemoDataStore.instance;

  @override
  Future<List<Exercise>> fetchAll() async => List.unmodifiable(_store.exercises);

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
    _store.exerciseSessions.add(
      ExerciseSession(
        id: _store.nextId('demo-session'),
        userId: userId,
        exerciseId: exerciseId,
        pitchAccuracy: pitchAccuracy,
        rhythmAccuracy: rhythmAccuracy,
        stability: stability,
        overallScore: overallScore,
        completedAt: DateTime.now(),
        durationSeconds: durationSeconds,
      ),
    );
  }
}

class DemoSongRepository implements SongRepository {
  final _store = DemoDataStore.instance;

  @override
  Future<List<Song>> fetchAll() async => List.unmodifiable(_store.songs);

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
    _store.songAttempts.add(
      SongAttempt(
        id: _store.nextId('demo-attempt'),
        userId: userId,
        songId: songId,
        pitchAccuracy: pitchAccuracy,
        rhythmAccuracy: rhythmAccuracy,
        stability: stability,
        melodicPrecision: melodicPrecision,
        overallScore: overallScoreOutOfTen,
        completedAt: DateTime.now(),
        durationSeconds: durationSeconds,
      ),
    );
  }
}

class DemoVocalRangeRepository implements VocalRangeRepository {
  final _store = DemoDataStore.instance;

  @override
  Future<VocalRangeResult?> fetchLatest(String userId) async => _store.latestVocalRange;

  @override
  Future<VocalRangeResult> save({
    required String userId,
    required int lowestNoteMidi,
    required int highestNoteMidi,
  }) async {
    final result = VocalRangeResult(
      id: _store.nextId('demo-range'),
      userId: userId,
      lowestNoteMidi: lowestNoteMidi,
      highestNoteMidi: highestNoteMidi,
      testedAt: DateTime.now(),
    );
    _store.latestVocalRange = result;
    return result;
  }
}

class DemoVoiceTypeRepository implements VoiceTypeRepository {
  final _store = DemoDataStore.instance;

  @override
  Future<VoiceTypeEstimate?> fetchLatest(String userId) async => _store.latestVoiceType;

  @override
  Future<List<VoiceTypeEstimate>> fetchRecent(String userId, {int limit = 60}) async =>
      [if (_store.latestVoiceType != null) _store.latestVoiceType!];

  @override
  Future<VoiceTypeEstimate> save({
    required String userId,
    required VoiceType estimatedType,
    required EstimateBasis basis,
  }) async {
    final estimate = VoiceTypeEstimate(
      id: _store.nextId('demo-voice'),
      userId: userId,
      estimatedType: estimatedType,
      basis: basis,
      createdAt: DateTime.now(),
    );
    _store.latestVoiceType = estimate;
    return estimate;
  }
}

class DemoProgressRepository implements ProgressRepository {
  final _store = DemoDataStore.instance;

  @override
  Future<ProgressSummary> fetchSummary(String userId) async {
    return computeProgressSummary(_store.exerciseSessions, _store.songAttempts);
  }
}
