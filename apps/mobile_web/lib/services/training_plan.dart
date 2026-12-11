import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'academy_catalog.dart';
import 'academy_log.dart';
import 'routine_builder.dart';
import 'singer_references.dart';
import 'singing_course.dart';

/// Un dia del plan.
class PlanDay {
  const PlanDay({required this.index, required this.title, required this.focus, required this.glyph, required this.goal, this.rest = false, this.finalCheck = false});
  final int index;
  final String title;
  final RoutineFocus focus;
  final String glyph;
  final String goal;

  /// Descanso activo: sesion corta y suave.
  final bool rest;

  /// Ultimo dia: repetir la prueba de voz para ver la evolucion.
  final bool finalCheck;
}

/// Estado guardado del plan.
class PlanState {
  const PlanState({required this.start, required this.minutes, required this.done});
  final DateTime start;
  final int minutes;
  final Set<int> done;

  /// Dia del plan que toca hoy (0 = primer dia).
  int get todayIndex {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).difference(start).inDays;
  }

  int get completed => done.length;
}

/// Plan diario personalizado: 30 dias en PRO, 8 en la version gratuita.
class TrainingPlan {
  static const proDays = 30;
  static const freeDays = 8;
  static const minuteOptions = [10, 15, 20, 30, 45];
  static const _key = 'training_plan_v1';

  static int daysFor({required bool pro}) => pro ? proDays : freeDays;

  static Future<PlanState?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return PlanState(
        start: DateTime.parse(j['s'] as String),
        minutes: (j['m'] as num).toInt(),
        done: {for (final d in j['d'] as List) (d as num).toInt()},
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> _save(PlanState s) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode({'s': s.start.toIso8601String().substring(0, 10), 'm': s.minutes, 'd': s.done.toList()..sort()}),
      );
    } catch (_) {}
  }

  /// Empieza (o reinicia) el plan hoy.
  static Future<PlanState> start(int minutes) async {
    final now = DateTime.now();
    final s = PlanState(start: DateTime(now.year, now.month, now.day), minutes: minutes, done: {});
    await _save(s);
    return s;
  }

  static Future<PlanState?> setMinutes(int minutes) async {
    final s = await load();
    if (s == null) return null;
    final n = PlanState(start: s.start, minutes: minutes, done: s.done);
    await _save(n);
    return n;
  }

  static Future<PlanState?> markDone(int day) async {
    final s = await load();
    if (s == null) return null;
    final n = PlanState(start: s.start, minutes: s.minutes, done: {...s.done, day});
    await _save(n);
    return n;
  }

  /// Minutos practicados desde [since] (ejercicios cantados y guiados).
  static Future<double> minutesSince(DateTime since) async {
    final log = await AcademyLog.load();
    return log.where((e) => !e.at.isBefore(since)).fold<int>(0, (a, e) => a + e.secs) / 60;
  }

  /// Un dia cuenta como hecho si entrenaste al menos el 60% de los minutos.
  static bool enough(double practiced, int planned) => practiced >= planned * 0.6;

  /// Los 30 dias. Semana 1 fundamentos, 2 agilidad, 3 registros y
  /// expresion, 4 estilo; cada 7 dias descanso activo y el ultimo,
  /// evaluacion final. Se personaliza con lo que mas te cuesta y tus
  /// generos favoritos.
  static Future<List<PlanDay>> days() async {
    final weak = await AcademyLog.weakest();
    final weakFocus = weak == null ? null : _focusForCategory(categoryOfTechnique(weak.$1.id)?.id);
    final genres = await GenrePrefs.load();
    final genre = _genreFocus(genres);

    const base = <RoutineFocus?>[
      // Semana 1: fundamentos (el plan gratuito son los primeros 8 dias).
      RoutineFocus.afinacion, RoutineFocus.fraseo, RoutineFocus.agilidad, RoutineFocus.afinacion,
      RoutineFocus.registros, RoutineFocus.interpretacion, null, RoutineFocus.afinacion,
      // Semana 2: agilidad y precision.
      RoutineFocus.agilidad, RoutineFocus.vibrato, RoutineFocus.registros, RoutineFocus.melismas, RoutineFocus.fraseo, null,
      // Semana 3: registros y expresion.
      RoutineFocus.registros, RoutineFocus.vibrato, RoutineFocus.melismas, RoutineFocus.agilidad, RoutineFocus.afinacion, RoutineFocus.interpretacion, null,
      // Semana 4: estilo.
      RoutineFocus.melismas, RoutineFocus.registros, RoutineFocus.vibrato, RoutineFocus.interpretacion, RoutineFocus.agilidad, RoutineFocus.fraseo, null,
      // Cierre.
      RoutineFocus.interpretacion, RoutineFocus.afinacion,
    ];
    final out = <PlanDay>[];
    for (var i = 0; i < base.length; i++) {
      var f = base[i];
      // Tu punto debil se repasa una vez por semana; tu genero en la semana 3 y 4.
      if (weakFocus != null && const {2, 10, 17, 24}.contains(i)) f = weakFocus;
      if (genre != null && const {19, 25, 28}.contains(i)) f = genre;
      if (f == null) {
        out.add(PlanDay(index: i, title: 'Descanso activo', focus: RoutineFocus.fraseo, glyph: 'respiracion', goal: 'Sesión corta y suave: respiración y calentamiento para que la voz descanse.', rest: true));
        continue;
      }
      final last = i == base.length - 1;
      out.add(PlanDay(
        index: i,
        title: last ? 'Evaluación final' : f.label,
        focus: f,
        glyph: last ? 'progreso' : _glyph(f),
        goal: last
            ? 'Entrená y repetí la prueba de "Descubrí tu voz" para comparar con el día 1.'
            : (f == weakFocus && const {2, 10, 17, 24}.contains(i)
                ? 'Refuerzo de lo que más te cuesta según tus resultados.'
                : _goal(f)),
        finalCheck: last,
      ));
    }
    return out;
  }

  /// Lecciones del curso que tocan en el dia [day]: las 40 lecciones
  /// repartidas en orden entre los dias de entrenamiento (no en descansos).
  static List<CourseLesson> lessonsFor(int day, List<PlanDay> days) {
    if (day < 0 || day >= days.length || days[day].rest) return const [];
    final training = [for (final d in days) if (!d.rest) d.index];
    final k = training.indexOf(day);
    final all = CourseProgress.allLessons;
    final from = (k * all.length / training.length).floor();
    final to = ((k + 1) * all.length / training.length).floor();
    return all.sublist(from, to);
  }

  static RoutineFocus? _focusForCategory(String? cat) => switch (cat) {
    'afinacion' || 'escalas' => RoutineFocus.afinacion,
    'melismas' || 'riffs' => RoutineFocus.melismas,
    'vibrato' => RoutineFocus.vibrato,
    'agilidad' || 'diccion' || 'articulacion' => RoutineFocus.agilidad,
    'registros' || 'pecho' || 'cabeza' || 'falsete' || 'mixta' || 'glissandos' => RoutineFocus.registros,
    'respiracion' || 'legato' || 'dinamicas' => RoutineFocus.fraseo,
    'interpretacion' || 'improvisacion' => RoutineFocus.interpretacion,
    _ => null,
  };

  static RoutineFocus? _genreFocus(Set<String> g) {
    for (final (name, f) in const [
      ('R&B', RoutineFocus.rnb),
      ('Soul', RoutineFocus.soul),
      ('Gospel', RoutineFocus.gospel),
      ('Rock', RoutineFocus.rock),
      ('Jazz', RoutineFocus.jazz),
      ('Balada', RoutineFocus.baladas),
      ('Clásico', RoutineFocus.clasico),
      ('Folklore', RoutineFocus.folclore),
      ('Pop', RoutineFocus.pop),
    ]) {
      if (g.contains(name)) return f;
    }
    return null;
  }

  static String _glyph(RoutineFocus f) => switch (f) {
    RoutineFocus.afinacion => 'afinacion',
    RoutineFocus.melismas => 'melisma',
    RoutineFocus.vibrato => 'vibrato',
    RoutineFocus.agilidad => 'agilidad',
    RoutineFocus.registros => 'transiciones',
    RoutineFocus.fraseo => 'fraseo',
    RoutineFocus.interpretacion => 'ornamentos',
    _ => 'runs',
  };

  static String _goal(RoutineFocus f) => switch (f) {
    RoutineFocus.afinacion => 'Cantar justo en la nota: imitación, intervalos y escalas.',
    RoutineFocus.melismas => 'Varias notas por sílaba, limpias y ligadas.',
    RoutineFocus.vibrato => 'Notas largas y libres para que el vibrato aparezca solo.',
    RoutineFocus.agilidad => 'Escalas y arpegios rápidos con precisión.',
    RoutineFocus.registros => 'Unir pecho y cabeza sin quiebres.',
    RoutineFocus.fraseo => 'Respirar bien y llevar la frase hasta el final.',
    RoutineFocus.interpretacion => 'Dinámicas, adornos e intención en la frase.',
    _ => 'Frases y recursos de tu género favorito.',
  };
}
