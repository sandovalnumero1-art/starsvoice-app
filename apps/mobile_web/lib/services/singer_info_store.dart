import 'package:shared_preferences/shared_preferences.dart';

import 'exercise_library.dart';

/// Respuestas de las preguntas de despues del registro, guardadas en el
/// telefono: la clasificacion de la voz las usa como pista (sexo, edad) y
/// los ejercicios para elegir el nivel (tiempo cantando).
class StoredSingerInfo {
  const StoredSingerInfo({required this.gender, required this.age, required this.experience});

  /// 'male', 'female' u 'other'.
  final String gender;
  final int age;

  /// 'none', 'under1', '1to3', '3to5' u 'over5'.
  final String experience;

  /// true hombre, false mujer, null si prefirio no decirlo.
  bool? get isMale => switch (gender) {
    'male' => true,
    'female' => false,
    _ => null,
  };

  ExerciseLevel get level => switch (experience) {
    'none' || 'under1' => ExerciseLevel.principiante,
    '1to3' || '3to5' => ExerciseLevel.intermedio,
    _ => ExerciseLevel.avanzado,
  };
}

class SingerInfoStore {
  static const _key = 'singer_info_v1';

  /// Lo ultimo cargado o guardado (para pantallas que no esperan).
  static StoredSingerInfo? cached;

  static Future<void> save({required String gender, required int age, required String experience}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, '$gender|$age|$experience');
    cached = StoredSingerInfo(gender: gender, age: age, experience: experience);
  }

  static Future<StoredSingerInfo?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return null;
      final parts = raw.split('|');
      return cached = StoredSingerInfo(gender: parts[0], age: int.parse(parts[1]), experience: parts[2]);
    } catch (_) {
      return null;
    }
  }
}
