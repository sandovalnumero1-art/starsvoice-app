import 'package:core_models/core_models.dart';

import '../../l10n/l10n.dart';

/// Estado en memoria para el modo demo: mismos datos que sembramos en
/// Supabase (supabase/migrations/*_seed_*.sql), pero sin backend. Vive
/// mientras dure la pestana/sesion del navegador -- no persiste, es
/// solo para poder clickear la app entera sin credenciales reales.
class DemoDataStore {
  DemoDataStore._();
  static final instance = DemoDataStore._();

  static const demoUserId = 'demo-user';

  final profile = Profile(
    id: demoUserId,
    fullName: 'Cantante Demo',
    avatarUrl: null,
    authProvider: 'demo',
    settings: const {},
    createdAt: DateTime.now().subtract(const Duration(days: 14)),
    updatedAt: DateTime.now(),
  );

  Entitlement entitlement = Entitlement(userId: demoUserId, plan: Plan.free, updatedAt: DateTime.now());

  List<Exercise> get exercises => [
    Exercise(
      id: 'demo-ex-1',
      slug: 'sostener-c4',
      title: t('Sostener una nota (Do4)'),
      kind: ExerciseKind.sostenerNota,
      difficulty: 1,
      targetPattern: const {
        'notes': [60],
        'note_duration_ms': 3000,
      },
      createdAt: DateTime.now(),
    ),
    Exercise(
      id: 'demo-ex-2',
      slug: 'repetir-do-re-mi',
      title: t('Repetir notas (Do-Re-Mi)'),
      kind: ExerciseKind.repetirNotas,
      difficulty: 1,
      targetPattern: const {
        'notes': [60, 62, 64],
        'note_duration_ms': 1500,
      },
      createdAt: DateTime.now(),
    ),
    Exercise(
      id: 'demo-ex-3',
      slug: 'intervalo-quinta',
      title: t('Intervalo de quinta justa (Do-Sol)'),
      kind: ExerciseKind.intervalos,
      difficulty: 2,
      targetPattern: const {
        'notes': [60, 67],
        'note_duration_ms': 1800,
      },
      createdAt: DateTime.now(),
    ),
    Exercise(
      id: 'demo-ex-4',
      slug: 'escala-mayor-do',
      title: t('Escala mayor de Do'),
      kind: ExerciseKind.escalas,
      difficulty: 2,
      targetPattern: const {
        'notes': [60, 62, 64, 65, 67, 69, 71, 72],
        'note_duration_ms': 1200,
      },
      createdAt: DateTime.now(),
    ),
    Exercise(
      id: 'demo-ex-5',
      slug: 'patron-do-mi-sol-mi-do',
      title: t('Patron melodico Do-Mi-Sol-Mi-Do'),
      kind: ExerciseKind.patronMelodico,
      difficulty: 2,
      targetPattern: const {
        'notes': [60, 64, 67, 64, 60],
        'note_duration_ms': 1500,
      },
      createdAt: DateTime.now(),
    ),
    Exercise(
      id: 'demo-ex-6',
      slug: 'arpegio-mayor-do',
      title: t('Arpegio mayor de Do'),
      kind: ExerciseKind.arpegios,
      difficulty: 3,
      targetPattern: const {
        'notes': [60, 64, 67, 72],
        'note_duration_ms': 1300,
      },
      createdAt: DateTime.now(),
    ),
  ];

  List<Song> get songs => [
    Song(
      id: 'demo-song-1',
      title: t('Himno a la Alegria (fragmento)'),
      artist: 'L. van Beethoven',
      difficulty: 1,
      keySignature: 'C',
      lowestNoteMidi: 62,
      highestNoteMidi: 67,
      durationSeconds: 8,
      licenseType: LicenseType.dominioPublico,
      lyricsAndMelody: const {
        'notes': [
          {'text': 'la', 'midi': 64, 'duration_ms': 600},
          {'text': 'la', 'midi': 64, 'duration_ms': 600},
          {'text': 'la', 'midi': 65, 'duration_ms': 600},
          {'text': 'la', 'midi': 67, 'duration_ms': 600},
          {'text': 'la', 'midi': 67, 'duration_ms': 600},
          {'text': 'la', 'midi': 65, 'duration_ms': 600},
          {'text': 'la', 'midi': 64, 'duration_ms': 600},
          {'text': 'la', 'midi': 62, 'duration_ms': 900},
        ],
      },
      createdAt: DateTime.now(),
    ),
    Song(
      id: 'demo-song-2',
      title: t('Ejercicio: escalera de Do'),
      artist: 'Vocal Trainer',
      difficulty: 1,
      keySignature: 'C',
      lowestNoteMidi: 60,
      highestNoteMidi: 67,
      durationSeconds: 6,
      licenseType: LicenseType.ejercicioInterno,
      lyricsAndMelody: const {
        'notes': [
          {'text': 'la', 'midi': 60, 'duration_ms': 500},
          {'text': 'la', 'midi': 62, 'duration_ms': 500},
          {'text': 'la', 'midi': 64, 'duration_ms': 500},
          {'text': 'la', 'midi': 65, 'duration_ms': 500},
          {'text': 'la', 'midi': 67, 'duration_ms': 700},
        ],
      },
      createdAt: DateTime.now(),
    ),
  ];

  VocalRangeResult? latestVocalRange = VocalRangeResult(
    id: 'demo-range-1',
    userId: demoUserId,
    lowestNoteMidi: 43, // G2
    highestNoteMidi: 64, // E4
    testedAt: DateTime.now().subtract(const Duration(days: 3)),
  );

  VoiceTypeEstimate? latestVoiceType = VoiceTypeEstimate(
    id: 'demo-voice-1',
    userId: demoUserId,
    estimatedType: VoiceType.baritono,
    basis: EstimateBasis.combinado,
    createdAt: DateTime.now().subtract(const Duration(days: 3)),
  );

  final List<ExerciseSession> exerciseSessions = [];
  final List<SongAttempt> songAttempts = [];

  int _idCounter = 0;
  String nextId(String prefix) => '$prefix-${_idCounter++}';
}
