import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'exercise_library.dart';
import 'singer_info_store.dart';
import 'technique_academy.dart';

/// Progreso de una tecnica: nivel actual (0-2), velocidad, ultimos puntajes.
class TechProgress {
  TechProgress({this.level = 0, this.speed = 1.0, List<int>? scores, this.goals = 0, this.sessions = 0})
    : scores = scores ?? [];
  int level;
  double speed;

  /// Ultimos puntajes (mas nuevo al final, maximo 6).
  final List<int> scores;

  /// Veces seguidas que se cumplio el objetivo medible en este nivel.
  int goals;
  int sessions;

  int? get last => scores.isEmpty ? null : scores.last;
  int get best => scores.isEmpty ? 0 : scores.reduce((a, b) => a > b ? a : b);

  Map<String, Object> toJson() => {'l': level, 's': speed, 'p': scores, 'g': goals, 'n': sessions};

  factory TechProgress.fromJson(Map<String, dynamic> j) => TechProgress(
    level: (j['l'] as num?)?.toInt() ?? 0,
    speed: (j['s'] as num?)?.toDouble() ?? 1.0,
    scores: [for (final v in (j['p'] as List? ?? const [])) (v as num).toInt()],
    goals: (j['g'] as num?)?.toInt() ?? 0,
    sessions: (j['n'] as num?)?.toInt() ?? 0,
  );
}

/// Que cambio despues de una practica (para mostrarlo).
class AdaptResult {
  const AdaptResult(this.message, {this.levelUp = false});
  final String? message;
  final bool levelUp;
}

/// Recuerda la practica de cada tecnica y adapta la siguiente sesion:
/// si cuesta, baja la velocidad (y despues el nivel); si sale bien varias
/// veces, sube el nivel.
class TechniqueProgressStore {
  static const _key = 'technique_progress_v1';
  static Map<String, TechProgress>? _cache;

  static Future<Map<String, TechProgress>> load() async {
    if (_cache != null) return _cache!;
    final out = <String, TechProgress>{};
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null) {
        (jsonDecode(raw) as Map<String, dynamic>).forEach((k, v) => out[k] = TechProgress.fromJson(v as Map<String, dynamic>));
      }
    } catch (_) {}
    return _cache = out;
  }

  static Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode({for (final e in _cache!.entries) e.key: e.value.toJson()}));
    } catch (_) {}
  }

  /// Nivel inicial segun la experiencia que contaste.
  static int defaultLevel() => switch (SingerInfoStore.cached?.level) {
    ExerciseLevel.avanzado => 2,
    ExerciseLevel.intermedio => 1,
    _ => 0,
  };

  static Future<TechProgress> of(String techId) async {
    final all = await load();
    return all[techId] ?? TechProgress(level: defaultLevel());
  }

  /// Registra el resultado y decide el proximo paso.
  static Future<AdaptResult> record(String techId, int level, int score, {bool? goalMet}) async {
    final all = await load();
    final p = all[techId] ?? TechProgress(level: defaultLevel());
    all[techId] = p;
    p.sessions++;
    p.scores.add(score);
    if (p.scores.length > 6) p.scores.removeAt(0);
    if (level != p.level) {
      // Practico otro nivel a mano: se toma como punto de partida.
      p.level = level;
      p.goals = 0;
    }
    final success = score >= 82 && goalMet != false;
    p.goals = success ? p.goals + 1 : 0;

    String? msg;
    var up = false;
    if (success && p.speed < 1.0) {
      p.speed = (p.speed + 0.15).clamp(0.7, 1.0);
      msg = 'Salió bien: la próxima vez va un poco más rápido.';
    } else if (p.goals >= 2 && p.level < 2) {
      p.level++;
      p.goals = 0;
      p.speed = 1.0;
      up = true;
      msg = '¡Subiste a {nivel}! La próxima práctica de esta técnica ya es de ese nivel.';
    } else if (success && p.level == 2 && p.speed < 1.25) {
      p.speed = (p.speed + 0.1).clamp(0.7, 1.25);
      msg = 'Dominás el nivel avanzado: la próxima vez va más rápido.';
    } else if (score < 55) {
      final recent = p.scores.length >= 2 && p.scores[p.scores.length - 2] < 55;
      if (p.speed > 0.7) {
        p.speed = (p.speed - 0.15).clamp(0.7, 1.25);
        msg = 'Te costó: la próxima vez va más lento para que lo afiances.';
      } else if (recent && p.level > 0) {
        p.level--;
        p.speed = 1.0;
        msg = 'Volvemos un nivel para afianzar la base. ¡Es parte del proceso!';
      }
    }
    await _save();
    return AdaptResult(msg, levelUp: up);
  }

  /// Ejercicio de la tecnica para tu nivel actual (rota entre los del nivel).
  static Future<(String slug, double speed)> next(String techId) async {
    final tech = TechniqueAcademy.byId(techId)!;
    final p = await of(techId);
    final lvl = p.level.clamp(0, tech.levels.length - 1);
    final idx = p.sessions % tech.levels[lvl].length;
    return (TechniqueAcademy.slugFor(techId, lvl, idx), p.speed);
  }

  /// Tu proxima sesion: primero lo que mas te cuesta, despues lo que nunca
  /// practicaste; siempre arranca calentando.
  static Future<List<String>> suggestedTechniques({int count = 4}) async {
    final all = await load();
    final practiced = all.entries.where((e) => e.value.last != null).toList()
      ..sort((a, b) => a.value.last!.compareTo(b.value.last!));
    final out = <String>['calentamiento'];
    for (final e in practiced) {
      if (out.length >= count) break;
      if (e.value.last! < 80 && !out.contains(e.key)) out.add(e.key);
    }
    for (final t in TechniqueAcademy.techniques) {
      if (out.length >= count) break;
      // Las practicas guiadas (sin microfono) no entran en la sesion cantada.
      if (!all.containsKey(t.id) && !out.contains(t.id) && !t.levels.first.any((e) => e.guided)) out.add(t.id);
    }
    for (final e in practiced) {
      if (out.length >= count) break;
      if (!out.contains(e.key)) out.add(e.key);
    }
    return out;
  }
}
