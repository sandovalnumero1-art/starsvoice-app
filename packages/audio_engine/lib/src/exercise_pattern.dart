/// Secuencia de notas objetivo de un ejercicio (sostener, repetir,
/// intervalos, escalas, patron melodico, arpegios: todos son, en el
/// fondo, una lista de notas MIDI con una duracion de sostenido).
class ExercisePattern {
  const ExercisePattern({required this.notes, this.noteDuration = const Duration(seconds: 2)});

  final List<int> notes;
  final Duration noteDuration;

  /// Parsea el `target_pattern` jsonb de la tabla `exercises`:
  /// {"notes": [60, 64, 67, 64, 60], "note_duration_ms": 1500}
  factory ExercisePattern.fromJson(Map<String, dynamic> json) {
    return ExercisePattern(
      notes: (json['notes'] as List).map((n) => n as int).toList(),
      noteDuration: Duration(milliseconds: (json['note_duration_ms'] as int?) ?? 2000),
    );
  }
}
