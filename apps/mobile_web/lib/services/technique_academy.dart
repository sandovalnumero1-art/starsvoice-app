import 'package:core_models/core_models.dart';
import 'package:flutter/material.dart';

import 'academy_catalog.dart';

/// Que se puede medir de verdad con el microfono en cada tecnica.
enum TechMeasure {
  /// Velocidad (Hz) y amplitud (cents) de la ondulacion en notas largas.
  vibrato,

  /// Rango y forma del volumen (crescendo, diminuendo, messa di voce).
  dynamics,

  /// Deslizar entre notas sin cortar (glissando, legato).
  glide,

  /// Saltos bruscos de afinacion (quiebres al cambiar de registro).
  breaks,

  /// Cuanto sostenes la nota sin cortar el aire.
  sustain,

  /// Notas cortas y separadas (staccato) o ligadas (legato).
  articulation,

  /// Notas rapidas que quedan definidas (melismas, runs, agilidad).
  agility,
}

/// Forma de volumen pedida en un ejercicio de dinamicas.
enum DynShape { cresc, dim, messa }

/// Tipo de fase de una practica guiada (sin microfono).
enum DrillMove { inhale, hold, exhale, sound, move, rest }

/// Una fase de una practica guiada: que hacer y cuantos segundos.
class DrillPhase {
  const DrillPhase(this.label, this.seconds, this.move);
  final String label;
  final int seconds;
  final DrillMove move;
}

/// Practica guiada con temporizador (respiracion, postura, preparacion):
/// la app guia el ritmo, no mide nada con el microfono.
class GuidedDrill {
  const GuidedDrill(this.phases, {this.cycles = 4});
  final List<DrillPhase> phases;
  final int cycles;
  int get seconds => phases.fold(0, (a, p) => a + p.seconds) * cycles;
}

/// Un ejercicio de una tecnica: patron en Do (0 = Do4) y duracion por nota.
class TechExercise {
  const TechExercise(
    this.title,
    this.kind,
    this.steps,
    this.ms,
    this.tip, {
    this.dyn,
    this.staccato = false,
    this.accompany,
    this.anim,
  }) : drill = null;

  /// Practica guiada sin microfono (ver [GuidedDrill]).
  const TechExercise.guided(this.title, this.tip, GuidedDrill this.drill, {this.anim})
    : kind = ExerciseKind.sostenerNota,
      steps = const [],
      ms = 0,
      dyn = null,
      staccato = false,
      accompany = null;

  final String title;
  final ExerciseKind kind;
  final List<int> steps;
  final int ms;

  /// Como hacerlo (una linea concreta).
  final String tip;
  final DynShape? dyn;
  final bool staccato;

  /// Armonizacion: la melodia que toca el piano (bajito) mientras cantas
  /// [steps] (tu segunda voz). Mismo largo que [steps].
  final List<int>? accompany;

  /// Practica guiada (sin microfono). Si no es null, [steps] esta vacio.
  final GuidedDrill? drill;

  /// Animacion 3D propia del ejercicio (si no, la de la tecnica).
  final String? anim;

  bool get guided => drill != null;
}

/// Una tecnica de la academia: explicacion, seguridad, que se mide y sus
/// ejercicios de principiante, intermedio y avanzado.
class Technique {
  const Technique({
    required this.id,
    required this.name,
    this.icon = Icons.music_note,
    required this.color,
    required this.summary,
    required this.how,
    required this.levels,
    this.measures = const [],
    this.safety,
    this.bias = 0,
    this.notMeasured,
    this.glyph,
    this.objective,
  });

  final String id;
  final String name;
  final IconData icon;
  final Color color;

  /// Que es, en una o dos oraciones simples.
  final String summary;

  /// Pasos para hacerlo bien.
  final List<String> how;

  /// [principiante, intermedio, avanzado].
  final List<List<TechExercise>> levels;
  final List<TechMeasure> measures;

  /// Aviso de cuidado especifico de la tecnica.
  final String? safety;

  /// Semitonos respecto del centro de tu tesitura (pecho abajo, cabeza arriba).
  final int bias;

  /// Lo que el microfono NO puede evaluar de esta tecnica.
  final String? notMeasured;

  /// Dibujo de la insignia (id de otra tecnica); si es null, el propio.
  final String? glyph;

  /// Para que sirve (una linea).
  final String? objective;

  String get glyphId => glyph ?? id;

  /// Todas sus practicas son guiadas (no usa el microfono).
  bool get guidedOnly => levels.every((l) => l.every((e) => e.guided));
}

const _gold = Color(0xFFFFC46B);

/// Aviso general de toda la academia.
const academySafety =
    'La app mide lo que se puede medir con el micrófono (afinación, vibrato, volumen, continuidad y duración). '
    'No puede saber si una técnica es sana para tu cuerpo solo por escucharla: si sentís dolor, molestia, '
    'picazón o ronquera, pará y descansá la voz. Si persiste, consultá a un profesional de la voz.';

const levelNames = ['Principiante', 'Intermedio', 'Avanzado'];

class TechniqueAcademy {
  static const slugPrefix = 'tec-';

  static final Map<String, Technique> _byId = {for (final t in techniques) t.id: t};
  static Technique? byId(String id) => _byId[id];

  static String slugFor(String techId, int level, int index) => '$slugPrefix$techId-$level-$index';

  /// Tecnica, nivel y ejercicio de un slug de la academia.
  static (Technique, int, TechExercise)? lookup(String slug) {
    if (!slug.startsWith(slugPrefix)) return null;
    final parts = slug.substring(slugPrefix.length).split('-');
    if (parts.length < 3) return null;
    final idx = int.tryParse(parts.removeLast());
    final lvl = int.tryParse(parts.removeLast());
    final tech = byId(parts.join('-'));
    if (tech == null || idx == null || lvl == null || lvl >= tech.levels.length) return null;
    final list = tech.levels[lvl];
    if (idx >= list.length) return null;
    return (tech, lvl, list[idx]);
  }

  /// Las tecnicas originales (sus ids guardan el progreso) y las del
  /// catalogo completo de la academia.
  static const techniques = <Technique>[..._core, ...extraTechniques];

  static const _core = <Technique>[
    Technique(
      id: 'calentamiento',
      name: 'Calentamiento y enfriamiento',
      icon: Icons.event_repeat,
      color: AppColorsLite.aqua,
      summary: 'Despierta la voz antes de cantar y la relaja al terminar, con sonidos suaves y sin esfuerzo.',
      how: [
        'Empezá siempre suave y en tu zona cómoda.',
        'Al terminar, bajá con "mmm" o trinos hacia tus graves para enfriar.',
      ],
      bias: -2,
      levels: [
        [
          TechExercise('Trino de labios 1-2-3-4-5', ExerciseKind.patronMelodico, [0, 2, 4, 5, 7, 5, 4, 2, 0], 900, 'Hacé vibrar los labios ("brrr") en cada nota, con el aire parejo.'),
          TechExercise('Enfriamiento "mmm" bajando', ExerciseKind.patronMelodico, [7, 5, 4, 2, 0], 1100, 'Boca cerrada y relajada, bajando sin empujar.'),
        ],
        [
          TechExercise('Sirena suave en "u"', ExerciseKind.patronMelodico, [0, 7, 12, 7, 0], 1000, 'Deslizá en "u" sin cortar, liviano arriba.'),
        ],
        [
          TechExercise('Trino en arpegio 1-3-5-8-5-3-1', ExerciseKind.arpegios, [0, 4, 7, 12, 7, 4, 0], 850, 'El "brrr" parejo también en la nota aguda.'),
          TechExercise('Enfriamiento hacia los graves', ExerciseKind.patronMelodico, [7, 5, 4, 2, 0, -3, -5], 1100, 'Bajá en "mmm" dejando que la voz se afloje.'),
        ],
      ],
    ),
    Technique(
      id: 'respiracion',
      name: 'Respiración',
      icon: Icons.trending_flat,
      color: AppColorsLite.blue,
      summary: 'Coordinar el aire para sostener notas y frases sin quedarte sin aire ni apretar la garganta.',
      how: [
        'Inspirá por la nariz expandiendo costillas y panza, sin subir los hombros.',
        'Soltá el aire de forma pareja, como si llenaras un globo despacio.',
      ],
      measures: [TechMeasure.sustain],
      levels: [
        [TechExercise('Nota larga de 5 segundos', ExerciseKind.sostenerNota, [4], 5000, 'Sostené en "u" con el volumen estable hasta el final.')],
        [TechExercise('Frase larga en un solo aire', ExerciseKind.escalas, [0, 2, 4, 5, 7, 9, 7, 5, 4, 2, 0], 800, 'Respirá una vez antes y llegá al final sin cortar.')],
        [TechExercise('Nota larga de 7 segundos', ExerciseKind.sostenerNota, [5], 7000, 'Administrá el aire: que el final suene igual que el principio.')],
      ],
    ),
    Technique(
      id: 'afinacion',
      name: 'Afinación',
      icon: Icons.tune,
      color: AppColorsLite.aqua,
      summary: 'Cantar justo en la nota. El piano te da la referencia y la app te muestra en tiempo real si estás arriba o abajo.',
      how: [
        'Escuchá la nota completa e imaginala antes de cantarla.',
        'Si la pista te marca abajo, pensá la nota un poco más arriba (y al revés).',
      ],
      levels: [
        [TechExercise('Unísono con el piano', ExerciseKind.repetirNotas, [0, 4, 2], 1300, 'Repetí cada nota sin deslizar.')],
        [TechExercise('Terceras y quintas', ExerciseKind.intervalos, [0, 4, 0, 7, 0], 1200, 'Saltá directo a la nota, sin pasar por las del medio.')],
        [TechExercise('Saltos de sexta y séptima', ExerciseKind.intervalos, [0, 9, 0, 10, 0, 11, 0], 1100, 'Pensá la nota de llegada antes de saltar.')],
      ],
    ),
    Technique(
      id: 'vibrato',
      name: 'Vibrato',
      icon: Icons.graphic_eq,
      color: AppColorsLite.violet,
      summary: 'Una ondulación suave y regular de la nota (unas 5 a 7 por segundo) que aparece cuando la voz está libre, no forzándola.',
      how: [
        'Primero sostené la nota recta y relajada.',
        'Después soltá la garganta y la mandíbula y dejá que la nota ondule sola.',
        'Si tiembla rápido o "golpea", bajá el volumen y relajá.',
      ],
      measures: [TechMeasure.vibrato],
      levels: [
        [TechExercise('Nota recta y soltar', ExerciseKind.sostenerNota, [4], 4000, 'Dos segundos recta, después dejá que ondule sola.')],
        [TechExercise('Vibrato en tres notas', ExerciseKind.sostenerNota, [0, 4, 7], 3000, 'Que el vibrato aparezca en las tres, parejo.')],
        [TechExercise('Vibrato al final de frase', ExerciseKind.patronMelodico, [7, 5, 4, 2, 0], 1800, 'Cada nota empieza recta y termina con vibrato.')],
      ],
    ),
    Technique(
      id: 'glissando',
      name: 'Glissando',
      icon: Icons.trending_up,
      color: AppColorsLite.blue,
      summary: 'Deslizar la voz de una nota a otra pasando por todas las alturas intermedias, sin cortar el sonido.',
      how: [
        'Cantá en "u" o "ng" y no cortes el aire entre las notas.',
        'Deslizá parejo, como una sirena, sin saltar.',
      ],
      measures: [TechMeasure.glide, TechMeasure.breaks],
      levels: [
        [TechExercise('Glissando de quinta', ExerciseKind.intervalos, [0, 7], 2000, 'Deslizá de la nota grave a la aguda sin cortar.')],
        [TechExercise('Glissando de octava ida y vuelta', ExerciseKind.intervalos, [0, 12, 0], 1800, 'Subí y bajá deslizando, liviano arriba.')],
        [TechExercise('Glissando de décima', ExerciseKind.intervalos, [0, 16, 0], 2000, 'Mantené la voz chica en lo agudo para no quebrar.')],
      ],
    ),
    Technique(
      id: 'melisma',
      name: 'Melismas',
      icon: Icons.audiotrack,
      color: AppColorsLite.pink,
      summary: 'Varias notas sobre una misma sílaba. Se empieza con 3 notas y se suman notas y velocidad.',
      how: [
        'Cantá todo en "a", sin meter una "h" entre notas.',
        'Primero lento y exacto; la velocidad llega sola.',
      ],
      measures: [TechMeasure.agility],
      levels: [
        [
          TechExercise('Melisma de 3 notas', ExerciseKind.patronMelodico, [4, 2, 0], 550, 'Tres notas ligadas en una "a".'),
          TechExercise('Melisma de 5 notas', ExerciseKind.patronMelodico, [0, 2, 4, 2, 0], 480, 'Cinco notas parejas, sin borronear.'),
        ],
        [TechExercise('Melisma de 7 notas', ExerciseKind.patronMelodico, [0, 2, 4, 5, 4, 2, 0], 380, 'Mismo volumen en todas las notas.')],
        [TechExercise('Melisma de 9 notas', ExerciseKind.patronMelodico, [7, 5, 4, 2, 0, 2, 4, 2, 0], 300, 'Rápido y liviano; si se borronea, usá "Lento".')],
      ],
    ),
    Technique(
      id: 'runs',
      name: 'Runs vocales',
      icon: Icons.bolt,
      color: AppColorsLite.amber,
      summary: 'Secuencias rápidas de notas típicas del pop, el soul, el gospel y el R&B, casi siempre sobre la escala pentatónica.',
      how: [
        'Aprendé el run lento, nota por nota, y después aceleralo.',
        'Voz liviana: los runs no se empujan.',
      ],
      measures: [TechMeasure.agility],
      levels: [
        [TechExercise('Run pentatónico lento', ExerciseKind.patronMelodico, [9, 7, 4, 2, 0], 450, 'Bajá ligado en "a", cada nota clara.')],
        [TechExercise('Run soul con giro', ExerciseKind.patronMelodico, [12, 9, 7, 9, 7, 4, 2, 0], 330, 'El giro (7-9-7) bien marcado.')],
        [TechExercise('Run de blues', ExerciseKind.patronMelodico, [12, 10, 7, 5, 3, 5, 3, 0], 260, 'Rápido, liviano y afinado hasta la última nota.')],
      ],
    ),
    Technique(
      id: 'agilidad',
      name: 'Agilidad vocal',
      icon: Icons.fitness_center_outlined,
      color: AppColorsLite.amber,
      summary: 'Escalas, arpegios, saltos e intervalos rápidos para que la voz responda con precisión.',
      how: ['Empezá lento y subí la velocidad solo cuando todas las notas salen verdes.', 'Mantené el aire constante.'],
      measures: [TechMeasure.agility],
      levels: [
        [TechExercise('Escala de 5 en "a"', ExerciseKind.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 600, 'Notas parejas y ligadas.')],
        [TechExercise('Arpegio rápido 1-3-5-8-5-3-1', ExerciseKind.arpegios, [0, 4, 7, 12, 7, 4, 0], 450, 'Saltos limpios, sin deslizar.')],
        [TechExercise('Terceras escalonadas', ExerciseKind.escalas, [0, 4, 2, 5, 4, 7, 5, 9, 7, 4, 0], 360, 'Pensá el patrón de a dos notas.')],
      ],
    ),
    Technique(
      id: 'mixta',
      name: 'Voz mixta',
      icon: Icons.circle,
      color: AppColorsLite.violet,
      summary: 'Coordinar pecho y cabeza para subir a los agudos con cuerpo, sin gritar y sin que la voz se quiebre.',
      how: [
        'Usá sílabas que ayudan: "gug", "nei", "mum".',
        'Al subir, pensá en una voz más chica, no más fuerte.',
      ],
      measures: [TechMeasure.breaks],
      levels: [
        [TechExercise('"Gug" 1-3-5-3-1', ExerciseKind.arpegios, [0, 4, 7, 4, 0], 900, '"Gug" corto, sin subir la laringe.')],
        [TechExercise('"Gug" 1-3-5-8-5-3-1', ExerciseKind.arpegios, [0, 4, 7, 12, 7, 4, 0], 850, 'En la nota aguda, más chico, no más fuerte.')],
        [TechExercise('"Nei" en octava y media', ExerciseKind.arpegios, [0, 4, 7, 12, 16, 12, 7, 4, 0], 750, '"Nei" brillante, como un quejido; si aprieta, bajá un tono.')],
      ],
    ),
    Technique(
      id: 'pecho',
      name: 'Voz de pecho',
      icon: Icons.fitness_center,
      color: AppColorsLite.pink,
      summary: 'El registro grave y medio, con el que hablás. Se trabaja la resonancia, la estabilidad y la proyección.',
      how: ['Hablá la frase primero y después cantala con la misma comodidad.', 'Apoyá el aire; no bajes la cabeza ni aprietes el cuello.'],
      measures: [TechMeasure.dynamics],
      bias: -4,
      levels: [
        [TechExercise('"Ma" 5-4-3-2-1', ExerciseKind.patronMelodico, [7, 5, 4, 2, 0], 1000, 'Como hablando, con la voz cómoda.')],
        [TechExercise('Proyección "ey" 1-3-5-3-1', ExerciseKind.arpegios, [0, 4, 7, 4, 0], 1100, 'Como llamando a alguien que está cerca.')],
        [TechExercise('"Ma-me-mi" en escala', ExerciseKind.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 700, 'Volumen parejo en todas las notas.')],
      ],
    ),
    Technique(
      id: 'cabeza',
      name: 'Voz de cabeza',
      icon: Icons.nightlight_round,
      color: AppColorsLite.blue,
      summary: 'El registro agudo, más liviano. Se desarrolla con comodidad, sin empujar desde el pecho.',
      how: ['Usá "u" o "i" livianas, como imitando a un búho.', 'Nada de fuerza: el volumen viene después.'],
      measures: [TechMeasure.breaks],
      bias: 4,
      levels: [
        [TechExercise('"U" liviana 5-4-3-2-1', ExerciseKind.patronMelodico, [7, 5, 4, 2, 0], 1000, 'Empezá arriba, suave y sin aire de más.')],
        [TechExercise('Búho "uu" 8-5-3-1', ExerciseKind.arpegios, [12, 7, 4, 0], 1000, 'Arriba liviano; al bajar, que no se corte.')],
        [TechExercise('Arpegio de cabeza 1-5-8-10-8-5-1', ExerciseKind.arpegios, [0, 7, 12, 16, 12, 7, 0], 850, 'La nota más aguda, la más chica.')],
      ],
    ),
    Technique(
      id: 'falsete',
      name: 'Falsete',
      icon: Icons.mic_none,
      color: AppColorsLite.violet,
      summary: 'Un sonido agudo, aireado y liviano. Se entrena el control, la afinación y el paso de pecho a falsete.',
      how: ['Dejá pasar un poco de aire y no aprietes.', 'Al pasar de pecho a falsete, que el cambio sea limpio.'],
      measures: [TechMeasure.breaks],
      bias: 5,
      levels: [
        [TechExercise('Falsete sostenido en "u"', ExerciseKind.sostenerNota, [7], 2600, 'Liviano y afinado, sin apretar.')],
        [TechExercise('Pecho → falsete (octava)', ExerciseKind.intervalos, [0, 12, 0], 1400, 'Abajo en pecho, arriba en falsete, y volvé.')],
        [TechExercise('Falsete ágil', ExerciseKind.patronMelodico, [7, 5, 4, 2, 0, 2, 4, 2, 0], 450, 'Rápido y liviano, cada nota clara.')],
      ],
    ),
    Technique(
      id: 'transiciones',
      name: 'Transiciones de registro',
      icon: Icons.arrow_upward,
      color: AppColorsLite.aqua,
      summary: 'Pasar de un registro a otro (el passaggio) de forma progresiva, sin cortes ni quiebres.',
      how: ['Usá "ng" o "u" y bajá el volumen al llegar a la zona de cambio.', 'Si aparece un quiebre, achicá la voz en vez de forzar.'],
      measures: [TechMeasure.breaks, TechMeasure.glide],
      levels: [
        [TechExercise('Sirena "ng" de quinta', ExerciseKind.intervalos, [0, 7, 0], 1500, 'Deslizá sin cortar, como una sirena.')],
        [TechExercise('Octava ligada en "u"', ExerciseKind.intervalos, [0, 12, 0], 1500, 'Ligado, sin escalón en el medio.')],
        [TechExercise('Sirena amplia 1-5-8-10-8-5-1', ExerciseKind.patronMelodico, [0, 7, 12, 16, 12, 7, 0], 800, 'Que no se note dónde cambia el registro.')],
      ],
    ),
    Technique(
      id: 'belting',
      name: 'Belting',
      icon: Icons.record_voice_over,
      color: AppColorsLite.amber,
      summary: 'Una emisión intensa y brillante en la zona media-aguda, como en el pop, el musical o el gospel. Se construye de a poco, sin forzar.',
      how: [
        'Partí de la voz hablada fuerte ("¡ey!"), no del grito.',
        'Vocales abiertas y brillantes ("ey", "yeah"), frases cortas.',
        'Si raspa o aprieta, bajá el tono y el volumen.',
      ],
      measures: [TechMeasure.dynamics],
      bias: 2,
      safety: 'El belting cansa la voz rápido. Hacé pocas repeticiones, tomá agua y pará ante cualquier molestia. Para avanzar en serio, buscá un profesor.',
      notMeasured: 'La app mide afinación y volumen, pero no puede saber si estás apretando la garganta.',
      levels: [
        [TechExercise('Llamada "¡ey!"', ExerciseKind.repetirNotas, [0, 2, 4], 900, 'Como llamar a alguien en la calle, sin gritar.')],
        [TechExercise('Belt "yeah" 1-3-5-3-1', ExerciseKind.arpegios, [0, 4, 7, 4, 0], 900, 'Brillante y corto; respirá entre repeticiones.')],
        [TechExercise('Frase belt', ExerciseKind.patronMelodico, [4, 7, 9, 7, 4], 1300, 'Intensa pero cómoda; si aprieta, bajá un tono.')],
      ],
    ),
    Technique(
      id: 'raspada',
      name: 'Voz raspada (introducción)',
      icon: Icons.lock_outline,
      color: AppColorsLite.error,
      summary: 'La textura áspera del rock, el blues y el soul. Acá entrenás la base segura: apoyo, quejido (twang) y ataques con aire.',
      how: [
        'Practicá primero el quejido suave ("ñee") y los acentos con aire.',
        'Nunca fuerces una textura que raspe la garganta.',
      ],
      measures: [TechMeasure.dynamics],
      safety: 'Las técnicas de distorsión vocal deben aprenderse con supervisión profesional. La app no te enseña a distorsionar: solo la preparación. Ante dolor, molestias o ronquera, suspendé la práctica.',
      notMeasured: 'La textura (el raspado) no se puede evaluar con el micrófono del celular.',
      levels: [
        [TechExercise('Quejido suave "ñee"', ExerciseKind.patronMelodico, [0, 2, 4, 2, 0], 1100, 'Sonido brillante y nasal, sin fuerza.')],
        [TechExercise('Acentos con aire "ja" (blues)', ExerciseKind.patronMelodico, [0, 3, 5, 3, 0], 1000, 'Ataque con aire, nunca golpe de garganta.')],
        [TechExercise('Frase blues con acento', ExerciseKind.patronMelodico, [7, 10, 12, 10, 7, 5, 3, 0], 700, 'Expresiva y limpia; la textura, solo con un profesor.')],
      ],
    ),
    Technique(
      id: 'resonancia',
      name: 'Resonancia',
      icon: Icons.circle_outlined,
      color: AppColorsLite.aqua,
      summary: 'Explorar dónde sentís que vibra el sonido (máscara, boca, pecho) para encontrar un timbre más claro y con menos esfuerzo.',
      how: ['Buscá un cosquilleo en labios y nariz con "mmm" y "ng".', 'Pasá a la vocal manteniendo esa sensación.'],
      levels: [
        [TechExercise('"Mmm" boca cerrada', ExerciseKind.patronMelodico, [7, 5, 4, 2, 0], 1000, 'Labios cerrados, dientes separados, lengua relajada.')],
        [TechExercise('"Ng" → "a"', ExerciseKind.arpegios, [0, 4, 7, 4, 0], 1000, 'Empezá en "ng" y abrí a "a" sin perder el brillo.')],
        [TechExercise('Brillo "nyah" en escala', ExerciseKind.escalas, [0, 2, 4, 5, 7, 9, 11, 12, 11, 9, 7, 5, 4, 2, 0], 600, 'Sonido brillante y adelante en todas las notas.')],
      ],
    ),
    Technique(
      id: 'dinamicas',
      name: 'Dinámicas',
      icon: Icons.insights_outlined,
      color: AppColorsLite.pink,
      summary: 'Controlar el volumen: crecer (crescendo), apagar (diminuendo), piano y forte, sin que se mueva la afinación.',
      how: ['Cambiá el volumen con el aire, no con la garganta.', 'Mantené la misma distancia al micrófono todo el ejercicio.'],
      measures: [TechMeasure.dynamics],
      notMeasured: 'El micrófono del celular puede emparejar el volumen: el rango medido es aproximado.',
      levels: [
        [TechExercise('Crescendo: de suave a fuerte', ExerciseKind.sostenerNota, [4], 4000, 'Empezá muy suave y crecé de a poco.', dyn: DynShape.cresc)],
        [TechExercise('Diminuendo: de fuerte a suave', ExerciseKind.sostenerNota, [7], 4000, 'Empezá firme y apagá sin desafinar.', dyn: DynShape.dim)],
        [TechExercise('Messa di voce', ExerciseKind.sostenerNota, [5], 6000, 'Suave → fuerte → suave, en la misma nota.', dyn: DynShape.messa)],
      ],
    ),
    Technique(
      id: 'legato',
      name: 'Legato y staccato',
      icon: Icons.straighten,
      color: AppColorsLite.blue,
      summary: 'Legato: notas unidas sin cortes. Staccato: notas cortas y separadas, con un ataque limpio.',
      how: ['Legato: el aire no se corta entre notas.', 'Staccato: notas cortas con "ja", la panza marca cada una.'],
      measures: [TechMeasure.articulation],
      levels: [
        [TechExercise('Legato 1-2-3-4-5', ExerciseKind.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 800, 'Todo ligado en "a", sin cortar el aire.')],
        [TechExercise('Staccato "ja" 1-3-5-3-1', ExerciseKind.arpegios, [0, 4, 7, 4, 0], 500, 'Notas cortas y separadas, como una risa.', staccato: true)],
        [TechExercise('Staccato en octava', ExerciseKind.arpegios, [0, 4, 7, 12, 7, 4, 0], 400, 'Cortas, afinadas y con el mismo ataque.', staccato: true)],
      ],
    ),
    Technique(
      id: 'fraseo',
      name: 'Fraseo e interpretación',
      icon: Icons.menu_book,
      color: AppColorsLite.violet,
      summary: 'Darle intención a la frase: dónde respirar, qué palabra acentuar, cómo crecer y cómo terminar.',
      how: ['Decidí antes dónde respirás y hacia qué nota va la frase.', 'Terminá las frases, no las cortes de golpe.'],
      measures: [TechMeasure.dynamics, TechMeasure.articulation],
      levels: [
        [TechExercise('Frase corta con final', ExerciseKind.patronMelodico, [0, 2, 4, 4, 2, 0], 900, 'Llevá la frase hacia la nota más alta y cerrá suave.')],
        [TechExercise('Frase con acento', ExerciseKind.patronMelodico, [0, 2, 4, 7, 4, 5, 2, 0], 750, 'Acentuá la nota más aguda, sin gritarla.')],
        [TechExercise('Frase larga expresiva', ExerciseKind.patronMelodico, [7, 9, 7, 5, 4, 2, 4, 5, 4, 2, 0], 650, 'Una sola intención de principio a fin.')],
      ],
    ),
    Technique(
      id: 'ornamentos',
      name: 'Ornamentaciones',
      icon: Icons.star,
      color: _gold,
      summary: 'Adornos cortos: apoyaturas (una nota que cae a otra), mordentes (ida y vuelta rápida) y giros.',
      how: ['El adorno es liviano; la nota principal es la que importa.', 'Aprendelo lento y después dale gracia.'],
      measures: [TechMeasure.agility],
      levels: [
        [TechExercise('Apoyaturas', ExerciseKind.patronMelodico, [2, 0, 5, 4, 9, 7], 600, 'La primera nota de cada par cae suave a la segunda.')],
        [TechExercise('Mordentes 1-2-1', ExerciseKind.patronMelodico, [0, 2, 0, 4, 5, 4, 7, 9, 7], 300, 'Ida y vuelta rápida, la nota principal firme.')],
        [TechExercise('Giro (grupetto)', ExerciseKind.patronMelodico, [4, 5, 4, 2, 4, 7, 9, 7, 5, 7], 260, 'Arriba, nota, abajo, nota: liviano y afinado.')],
      ],
    ),
  ];
}

/// Colores sin depender del paquete de diseno (este archivo lo usa la
/// biblioteca de ejercicios, que es logica pura).
class AppColorsLite {
  static const aqua = Color(0xFF4FF2D2);
  static const blue = Color(0xFF5CD2FF);
  static const violet = Color(0xFFA98BFF);
  static const pink = Color(0xFFFF6BC9);
  static const amber = Color(0xFFFFB347);
  static const error = Color(0xFFFF5E6C);
}

const _solfege = ['Do', 'Do#', 'Re', 'Re#', 'Mi', 'Fa', 'Fa#', 'Sol', 'Sol#', 'La', 'La#', 'Si'];

/// Nombre de la nota en solfeo con su octava (60 = Do4).
String noteWithOctave(int midi) => '${_solfege[midi % 12]}${midi ~/ 12 - 1}';
