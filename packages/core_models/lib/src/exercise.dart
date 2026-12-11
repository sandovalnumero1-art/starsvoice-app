enum ExerciseKind {
  sostenerNota,
  repetirNotas,
  intervalos,
  escalas,
  patronMelodico,
  arpegios,
}

ExerciseKind _kindFromString(String value) {
  const map = {
    'sostener_nota': ExerciseKind.sostenerNota,
    'repetir_notas': ExerciseKind.repetirNotas,
    'intervalos': ExerciseKind.intervalos,
    'escalas': ExerciseKind.escalas,
    'patron_melodico': ExerciseKind.patronMelodico,
    'arpegios': ExerciseKind.arpegios,
  };
  final kind = map[value];
  if (kind == null) throw ArgumentError('kind desconocido: $value');
  return kind;
}

class Exercise {
  const Exercise({
    required this.id,
    required this.slug,
    required this.title,
    required this.kind,
    required this.difficulty,
    required this.targetPattern,
    required this.createdAt,
  });

  factory Exercise.fromJson(Map<String, dynamic> json) {
    return Exercise(
      id: json['id'] as String,
      slug: json['slug'] as String,
      title: json['title'] as String,
      kind: _kindFromString(json['kind'] as String),
      difficulty: json['difficulty'] as int,
      targetPattern: Map<String, dynamic>.from(json['target_pattern'] as Map),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  final String id;
  final String slug;
  final String title;
  final ExerciseKind kind;
  final int difficulty;
  final Map<String, dynamic> targetPattern;
  final DateTime createdAt;
}

class ExerciseSession {
  const ExerciseSession({
    required this.id,
    required this.userId,
    required this.exerciseId,
    required this.pitchAccuracy,
    required this.overallScore,
    required this.completedAt,
    required this.durationSeconds,
    this.rhythmAccuracy,
    this.stability,
  });

  factory ExerciseSession.fromJson(Map<String, dynamic> json) {
    return ExerciseSession(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      exerciseId: json['exercise_id'] as String,
      pitchAccuracy: (json['pitch_accuracy'] as num).toDouble(),
      rhythmAccuracy: (json['rhythm_accuracy'] as num?)?.toDouble(),
      stability: (json['stability'] as num?)?.toDouble(),
      overallScore: (json['overall_score'] as num).toDouble(),
      completedAt: DateTime.parse(json['completed_at'] as String),
      durationSeconds: json['duration_seconds'] as int,
    );
  }

  final String id;
  final String userId;
  final String exerciseId;
  final double pitchAccuracy;
  final double? rhythmAccuracy;
  final double? stability;
  final double overallScore;
  final DateTime completedAt;
  final int durationSeconds;
}
