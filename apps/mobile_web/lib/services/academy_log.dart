import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import 'academy_catalog.dart';
import 'technique_academy.dart';
import 'technique_progress_store.dart';

/// Una practica de la academia (cantada o guiada). No guarda audio.
class PracticeEntry {
  const PracticeEntry({required this.at, required this.tech, required this.secs, this.score, this.pitch, this.rhythm, this.goalMet});
  final DateTime at;
  final String tech;
  final int secs;

  /// null en las practicas guiadas (no se puntuan).
  final int? score;
  final int? pitch;
  final int? rhythm;
  final bool? goalMet;

  Map<String, Object?> toJson() => {
    'a': at.millisecondsSinceEpoch,
    't': tech,
    's': secs,
    if (score != null) 'p': score,
    if (pitch != null) 'f': pitch,
    if (rhythm != null) 'r': rhythm,
    if (goalMet != null) 'g': goalMet,
  };

  factory PracticeEntry.fromJson(Map<String, dynamic> j) => PracticeEntry(
    at: DateTime.fromMillisecondsSinceEpoch((j['a'] as num).toInt()),
    tech: j['t'] as String,
    secs: (j['s'] as num?)?.toInt() ?? 0,
    score: (j['p'] as num?)?.toInt(),
    pitch: (j['f'] as num?)?.toInt(),
    rhythm: (j['r'] as num?)?.toInt(),
    goalMet: j['g'] as bool?,
  );
}

/// Insignia de logro.
class AcademyBadge {
  const AcademyBadge(this.id, this.title, this.detail, this.glyph, {required this.earned});
  final String id;
  final String title;
  final String detail;
  final String glyph;
  final bool earned;
}

/// Los 5 niveles generales de la academia.
const academyTiers = ['Principiante', 'Básico', 'Intermedio', 'Intermedio avanzado', 'Avanzado'];

/// Resumen para la pantalla de progreso.
class AcademyStats {
  const AcademyStats({
    required this.exercises,
    required this.techniques,
    required this.sessions,
    required this.minutes,
    required this.weekDays,
    required this.weeklyGoal,
    required this.tier,
    required this.tierProgress,
    required this.tierHint,
    required this.pitchTrend,
    required this.rhythmTrend,
    required this.byCategory,
    required this.badges,
    required this.recent,
  });
  final int exercises;
  final int techniques;

  /// Dias distintos con practica.
  final int sessions;
  final int minutes;

  /// Dias con practica en los ultimos 7.
  final int weekDays;
  final int weeklyGoal;
  final int tier;
  final double tierProgress;
  final String tierHint;

  /// Afinacion y ritmo medidos (promedio por dia, viejo → nuevo).
  final List<int> pitchTrend;
  final List<int> rhythmTrend;

  /// Ultimo puntaje promedio por categoria (id → %).
  final Map<String, int> byCategory;
  final List<AcademyBadge> badges;
  final List<PracticeEntry> recent;
}

class AcademyLog {
  static const _key = 'academy_log_v1';
  static const _goalKey = 'academy_week_goal_v1';
  static const _max = 400;
  static List<PracticeEntry>? _cache;

  static Future<List<PracticeEntry>> load() async {
    if (_cache != null) return _cache!;
    final out = <PracticeEntry>[];
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null) {
        for (final e in jsonDecode(raw) as List) {
          out.add(PracticeEntry.fromJson(e as Map<String, dynamic>));
        }
      }
    } catch (_) {}
    return _cache = out;
  }

  static Future<void> add(PracticeEntry e) async {
    final all = await load();
    all.add(e);
    if (all.length > _max) all.removeRange(0, all.length - _max);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode([for (final x in all) x.toJson()]));
    } catch (_) {}
  }

  static Future<int> weeklyGoal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_goalKey) ?? 4;
    } catch (_) {
      return 4;
    }
  }

  static Future<void> setWeeklyGoal(int days) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_goalKey, days.clamp(1, 7));
    } catch (_) {}
  }

  /// Puntaje del intento anterior de la misma tecnica (para comparar).
  static Future<int?> previousScore(String tech) async {
    final all = await load();
    for (var i = all.length - 1; i >= 0; i--) {
      if (all[i].tech == tech && all[i].score != null) return all[i].score;
    }
    return null;
  }

  /// Nivel general (0-4): combina el nivel alcanzado en cada tecnica, tus
  /// ultimos resultados y la cantidad de tecnicas trabajadas. No alcanza con
  /// repetir mucho un solo ejercicio.
  static (int tier, double progress, String hint) tierOf(Map<String, TechProgress> progress) {
    final practiced = progress.entries.where((e) => e.value.last != null).toList();
    if (practiced.isEmpty) return (0, 0, 'Practicá tus primeras técnicas para empezar a subir.');
    var mastery = 0.0;
    for (final e in practiced) {
      final p = e.value;
      final recent = p.scores.length >= 2 ? (p.scores[p.scores.length - 1] + p.scores[p.scores.length - 2]) / 2 : p.last!.toDouble();
      mastery += p.level + ((recent - 55) / 40).clamp(0.0, 1.0);
    }
    mastery /= practiced.length;
    final raw = (mastery / 3 * 5).clamp(0.0, 4.999);
    // Cada nivel pide variedad: 3, 6, 10 y 15 tecnicas trabajadas.
    const needed = [0, 3, 6, 10, 15];
    var tier = raw.floor();
    while (tier > 0 && practiced.length < needed[tier]) {
      tier--;
    }
    final capped = tier < raw.floor();
    final prog = capped ? 1.0 : raw - raw.floor();
    final hint = tier >= 4
        ? 'Nivel máximo: seguí refinando y probá técnicas nuevas.'
        : capped
        ? 'Para subir, trabajá al menos ${needed[tier + 1]} técnicas distintas (llevás ${practiced.length}).'
        : 'Para subir: consolidá tus técnicas con resultados de 80% o más y pasá de nivel en cada una.';
    return (tier, prog, hint);
  }

  static Future<AcademyStats> stats() async {
    final log = await load();
    final progress = await TechniqueProgressStore.load();
    final goal = await weeklyGoal();
    final now = DateTime.now();
    String day(DateTime d) => '${d.year}-${d.month}-${d.day}';
    final days = {for (final e in log) day(e.at)};
    final week = {
      for (final e in log)
        if (now.difference(e.at).inDays < 7) day(e.at),
    };
    final techs = {for (final e in log) e.tech, ...progress.keys};

    // Evolucion de afinacion y ritmo: promedio por dia de practica.
    final perDayPitch = <String, List<int>>{}, perDayRhythm = <String, List<int>>{};
    for (final e in log) {
      if (e.pitch != null) perDayPitch.putIfAbsent(day(e.at), () => []).add(e.pitch!);
      if (e.rhythm != null) perDayRhythm.putIfAbsent(day(e.at), () => []).add(e.rhythm!);
    }
    List<int> trend(Map<String, List<int>> m) {
      final v = [for (final l in m.values) (l.reduce((a, b) => a + b) / l.length).round()];
      return v.length > 12 ? v.sublist(v.length - 12) : v;
    }

    final byCat = <String, int>{};
    for (final c in academyCategories) {
      final s = [
        for (final id in c.techIds)
          if (progress[id]?.last != null) progress[id]!.last!,
      ];
      if (s.isNotEmpty) byCat[c.id] = (s.reduce((a, b) => a + b) / s.length).round();
    }

    final (tier, prog, hint) = tierOf(progress);
    final scored = log.where((e) => e.score != null).toList();
    final pitchBest = scored.where((e) => e.pitch != null).map((e) => e.pitch!).fold(0, math.max);
    final mastered = progress.values.where((p) => p.level >= 2 && p.best >= 82).length;
    final melismaDone = (progress['melisma']?.level ?? 0) >= 1;
    var streak = 0;
    for (var d = 0; d < 60; d++) {
      if (days.contains(day(now.subtract(Duration(days: d))))) {
        streak++;
      } else if (d > 0) {
        break;
      }
    }
    final pitchFirst = scored.where((e) => e.pitch != null).take(3).map((e) => e.pitch!).toList();
    final pitchLast = scored.where((e) => e.pitch != null).toList().reversed.take(3).map((e) => e.pitch!).toList();
    double avg(List<int> l) => l.isEmpty ? 0 : l.reduce((a, b) => a + b) / l.length;
    final improvedPitch = pitchFirst.length >= 3 && pitchLast.length >= 3 && scored.length >= 6 && avg(pitchLast) - avg(pitchFirst) >= 8;

    final badges = <AcademyBadge>[
      AcademyBadge('first', 'Primera práctica', 'Completaste tu primer ejercicio.', 'calentamiento', earned: log.isNotEmpty),
      AcademyBadge('ten', '10 ejercicios', 'Completaste 10 ejercicios.', 'agilidad', earned: log.length >= 10),
      AcademyBadge('fifty', '50 ejercicios', 'Completaste 50 ejercicios.', 'runs', earned: log.length >= 50),
      AcademyBadge('explorer', 'Explorador', 'Trabajaste 10 técnicas distintas.', 'resonancia', earned: techs.length >= 10),
      AcademyBadge('pitch', 'Oído fino', 'Llegaste a 90% de afinación en un ejercicio.', 'afinacion', earned: pitchBest >= 90),
      AcademyBadge('improve', 'Mejoraste tu afinación', 'Tus últimos ejercicios afinan bastante mejor que los primeros.', 'transiciones', earned: improvedPitch),
      AcademyBadge('master', 'Dominio', 'Dominaste el nivel avanzado de una técnica.', 'ornamentos', earned: mastered >= 1),
      AcademyBadge('melisma', 'Melismas', 'Pasaste del nivel principiante de melismas.', 'melisma', earned: melismaDone),
      AcademyBadge('week', 'Objetivo semanal', 'Practicaste los días que te propusiste esta semana.', 'rutina', earned: week.length >= goal),
      AcademyBadge('streak', 'Constancia', '3 días seguidos de práctica.', 'progreso', earned: streak >= 3),
    ];

    return AcademyStats(
      exercises: log.length,
      techniques: techs.length,
      sessions: days.length,
      minutes: (log.fold(0, (a, e) => a + e.secs) / 60).round(),
      weekDays: week.length,
      weeklyGoal: goal,
      tier: tier,
      tierProgress: prog,
      tierHint: hint,
      pitchTrend: trend(perDayPitch),
      rhythmTrend: trend(perDayRhythm),
      byCategory: byCat,
      badges: badges,
      recent: log.reversed.take(8).toList(),
    );
  }

  /// Para el profesor: la tecnica mas floja con datos.
  static Future<(Technique, int)?> weakest() async {
    final progress = await TechniqueProgressStore.load();
    (Technique, int)? out;
    for (final e in progress.entries) {
      final t = TechniqueAcademy.byId(e.key);
      final last = e.value.last;
      if (t == null || last == null) continue;
      if (out == null || last < out.$2) out = (t, last);
    }
    return out;
  }
}
