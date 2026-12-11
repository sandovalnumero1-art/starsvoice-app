import 'package:core_models/core_models.dart';

import 'exercise_library.dart';
import 'melody_session.dart';
import 'technique_academy.dart';
import 'technique_progress_store.dart';

/// Objetivo de una rutina.
enum RoutineFocus {
  afinacion('Mejorar afinación'),
  melismas('Aprender melismas'),
  vibrato('Trabajar vibrato'),
  agilidad('Mejorar agilidad'),
  registros('Coordinar registros'),
  fraseo('Desarrollar fraseo'),
  interpretacion('Mejorar interpretación'),
  pop('Género: pop'),
  baladas('Género: baladas'),
  soul('Género: soul'),
  rnb('Género: R&B'),
  rock('Género: rock'),
  gospel('Género: gospel'),
  jazz('Género: jazz'),
  clasico('Género: clásico'),
  folclore('Género: folclore');

  const RoutineFocus(this.label);
  final String label;
  bool get isGenre => index >= RoutineFocus.pop.index;
}

/// Un ejercicio de la rutina.
class RoutineItem {
  const RoutineItem({required this.block, required this.tech, required this.level, required this.exercise, required this.secs, this.sung});
  final String block;
  final Technique tech;
  final int level;
  final TechExercise exercise;
  final int secs;

  /// Ejercicio cantado (null: practica guiada sin microfono).
  final Exercise? sung;
}

class Routine {
  const Routine(this.minutes, this.focus, this.items);
  final int minutes;
  final RoutineFocus focus;
  final List<RoutineItem> items;
  int get secs => items.fold(0, (a, i) => a + i.secs);
}

const routineMinutes = [10, 20, 30, 45, 60];

/// Arma rutinas de 10 a 60 minutos con la estructura: preparacion corporal,
/// calentamiento, respiracion, afinacion, tecnica principal y aplicacion
/// musical. Cada ejercicio va en tu nivel actual de esa tecnica.
class RoutineBuilder {
  static const _blocks = <(String, double, List<String>)>[
    ('Preparación corporal', 0.06, ['resp_postura']),
    ('Calentamiento', 0.17, ['trino_labios', 'humming', 'vocalizaciones', 'calentamiento', 'semiocluidos']),
    ('Respiración', 0.10, ['resp_costo', 'resp_aire_voz', 'respiracion', 'resp_exhalacion']),
    ('Afinación', 0.15, ['afinacion', 'imitacion', 'notas_sostenidas', 'intervalos']),
  ];

  static const _main = <RoutineFocus, List<String>>{
    RoutineFocus.afinacion: ['afinacion', 'imitacion', 'intervalos', 'afin_ascendente', 'afin_descendente', 'solfeo'],
    RoutineFocus.melismas: ['melisma', 'melisma_penta', 'mordentes', 'grupetos', 'melisma_saltos', 'riffs'],
    RoutineFocus.vibrato: ['vib_preparacion', 'vibrato', 'tono_recto', 'vib_final', 'vib_alturas'],
    RoutineFocus.agilidad: ['agilidad', 'escalas_mayores', 'pentatonicas', 'arpegios', 'runs', 'agilidad_articulatoria'],
    RoutineFocus.registros: ['transiciones', 'sirenas', 'pasaje', 'mixta', 'cabeza', 'pecho', 'saltos_octava'],
    RoutineFocus.fraseo: ['resp_fraseo', 'fraseo', 'legato_puro', 'dinamica_expresiva', 'articulacion_expresiva'],
    RoutineFocus.interpretacion: ['fraseo', 'dinamica_expresiva', 'articulacion_expresiva', 'ornamentos', 'vib_expresivo'],
    RoutineFocus.pop: ['pop', 'riffs', 'legato_puro', 'intensidades'],
    RoutineFocus.baladas: ['baladas', 'vib_final', 'legato_puro', 'dinamica_expresiva'],
    RoutineFocus.soul: ['soul', 'melisma_penta', 'riffs', 'dinamica_expresiva'],
    RoutineFocus.rnb: ['rnb', 'runs', 'pentatonicas', 'rnb_avanzado'],
    RoutineFocus.rock: ['rock', 'intensidades', 'twang', 'belting'],
    RoutineFocus.gospel: ['gospel', 'runs', 'melisma', 'belting'],
    RoutineFocus.jazz: ['jazz', 'arpegios', 'improvisacion', 'escalas_menores'],
    RoutineFocus.clasico: ['clasico', 'legato_puro', 'messa_di_voce', 'modificacion_vocalica'],
    RoutineFocus.folclore: ['folclore', 'fraseo', 'ornamentos', 'legato_puro'],
  };

  static const _applied = <RoutineFocus, List<String>>{
    RoutineFocus.afinacion: ['pop', 'baladas'],
    RoutineFocus.melismas: ['soul', 'gospel'],
    RoutineFocus.vibrato: ['baladas', 'vib_expresivo'],
    RoutineFocus.agilidad: ['rnb', 'gospel'],
    RoutineFocus.registros: ['baladas', 'pop'],
    RoutineFocus.fraseo: ['baladas', 'folclore'],
    RoutineFocus.interpretacion: ['baladas', 'pop', 'soul'],
  };

  /// Segundos aproximados de un ejercicio (con explicacion y resultado).
  static int secondsOf(TechExercise ex, {double speed = 1}) {
    final drill = ex.drill;
    if (drill != null) return drill.seconds + 10;
    final ms = (ex.ms / speed).round();
    final session = MelodySession(buildMelodyRounds([for (final s in ex.steps) 60 + s], ms));
    return (session.totalMs / 1000).round() + 25;
  }

  static Future<Routine> build(int minutes, RoutineFocus focus) async {
    final total = minutes * 60;
    final blocks = <(String, double, List<String>)>[
      ..._blocks,
      ('Técnica principal', 0.37, _main[focus]!),
      ('Aplicación musical', 0.15, focus.isGenre ? [_main[focus]!.first] : _applied[focus]!),
    ];
    final items = <RoutineItem>[];
    final used = <String, int>{};
    var carry = 0;
    for (final (name, frac, ids) in blocks) {
      final budget = (total * frac).round() + carry;
      var spent = 0;
      var k = 0;
      // Al menos un ejercicio por bloque; despues hasta llenar el tiempo.
      while (k < ids.length * 4) {
        final tech = TechniqueAcademy.byId(ids[k % ids.length]);
        k++;
        if (tech == null) continue;
        final p = await TechniqueProgressStore.of(tech.id);
        final lvl = p.level.clamp(0, tech.levels.length - 1);
        final list = tech.levels[lvl];
        final n = used[tech.id] ?? 0;
        if (n >= 3) continue;
        used[tech.id] = n + 1;
        final idx = (p.sessions + n) % list.length;
        final ex = list[idx];
        final secs = secondsOf(ex, speed: p.speed);
        if (spent > 0 && spent + secs > budget + 20) break;
        final slug = TechniqueAcademy.slugFor(tech.id, lvl, idx);
        items.add(
          RoutineItem(block: name, tech: tech, level: lvl, exercise: ex, secs: secs, sung: ex.guided ? null : ExerciseLibrary.academyExercise(slug)),
        );
        spent += secs;
        if (spent >= budget) break;
      }
      carry = budget - spent;
    }
    return Routine(minutes, focus, items);
  }
}
