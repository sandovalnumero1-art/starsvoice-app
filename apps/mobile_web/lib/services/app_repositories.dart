import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'demo/demo_repositories.dart';
import 'exercise_repository.dart';
import 'firestore_repositories.dart';
import 'profile_repository.dart';
import 'progress_repository.dart';
import 'song_repository.dart';
import 'vocal_range_repository.dart';
import 'voice_type_repository.dart';

/// Agrupa todos los repositorios para no tener que pasar 6 parametros
/// sueltos por cada pantalla. Dos formas de armarlo: contra Supabase
/// real, o con datos de mentira en memoria (modo demo, sin backend).
class AppRepositories {
  const AppRepositories({
    required this.profile,
    required this.exercise,
    required this.song,
    required this.vocalRange,
    required this.voiceType,
    required this.progress,
  });

  factory AppRepositories.supabase(SupabaseClient client) => AppRepositories(
    profile: SupabaseProfileRepository(client),
    exercise: SupabaseExerciseRepository(client),
    song: SupabaseSongRepository(client),
    vocalRange: SupabaseVocalRangeRepository(client),
    voiceType: SupabaseVoiceTypeRepository(client),
    progress: SupabaseProgressRepository(client),
  );

  /// StarsVoice: datos de cada usuario en Firestore.
  factory AppRepositories.firebase() {
    final db = FirebaseFirestore.instance;
    return AppRepositories(
      profile: FirestoreProfileRepository(db, fb.FirebaseAuth.instance),
      exercise: FirestoreExerciseRepository(db),
      song: FirestoreSongRepository(db),
      vocalRange: FirestoreVocalRangeRepository(db),
      voiceType: FirestoreVoiceTypeRepository(db),
      progress: FirestoreProgressRepository(db),
    );
  }

  factory AppRepositories.demo() => AppRepositories(
    profile: DemoProfileRepository(),
    exercise: DemoExerciseRepository(),
    song: DemoSongRepository(),
    vocalRange: DemoVocalRangeRepository(),
    voiceType: DemoVoiceTypeRepository(),
    progress: DemoProgressRepository(),
  );

  final ProfileRepository profile;
  final ExerciseRepository exercise;
  final SongRepository song;
  final VocalRangeRepository vocalRange;
  final VoiceTypeRepository voiceType;
  final ProgressRepository progress;
}
