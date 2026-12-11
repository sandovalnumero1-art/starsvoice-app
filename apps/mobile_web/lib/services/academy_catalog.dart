import 'package:core_models/core_models.dart';
import 'package:flutter/material.dart';

import 'technique_academy.dart';

// Catalogo completo de StarsVoice Academy: las 30 categorias y las tecnicas
// que se suman a las 20 originales (technique_academy.dart). Todos los
// patrones estan en Do (0 = Do4) y se transportan solos a tu tesitura.

typedef _E = TechExercise;
typedef _K = ExerciseKind;
typedef _P = DrillPhase;
typedef _M = DrillMove;

const _aqua = AppColorsLite.aqua;
const _blue = AppColorsLite.blue;
const _violet = AppColorsLite.violet;
const _pink = AppColorsLite.pink;
const _amber = AppColorsLite.amber;
const _red = AppColorsLite.error;
const _gold = Color(0xFFFFC46B);

/// Herramientas de la academia que no son una lista de tecnicas.
enum AcademyTool { earTraining, routines, teacher, progress }

class AcademyCategory {
  const AcademyCategory(this.id, this.name, this.glyph, this.color, this.blurb, this.techIds, {this.tool});
  final String id;
  final String name;

  /// Dibujo de la insignia (id de tecnica de tech_glyph).
  final String glyph;
  final Color color;
  final String blurb;
  final List<String> techIds;
  final AcademyTool? tool;
}

/// Las 30 categorias, en el orden de la academia.
const academyCategories = <AcademyCategory>[
  AcademyCategory('respiracion', 'Respiración y apoyo vocal', 'respiracion', _blue, 'Coordinar el aire con la voz, sin tensión.', [
    'resp_costo',
    'resp_exhalacion',
    'resp_aire_voz',
    'resp_fraseo',
    'resp_postura',
    'respiracion',
  ]),
  AcademyCategory('calentamiento', 'Calentamiento vocal', 'calentamiento', _aqua, 'Despertar la voz con sonidos suaves.', [
    'calentamiento',
    'trino_labios',
    'trino_lengua',
    'humming',
    'semiocluidos',
    'vocalizaciones',
  ]),
  AcademyCategory('afinacion', 'Afinación y control tonal', 'afinacion', _aqua, 'Cantar justo en la nota, con referencia en vivo.', [
    'afinacion',
    'imitacion',
    'notas_sostenidas',
    'afin_ascendente',
    'afin_descendente',
    'solfeo',
  ]),
  AcademyCategory('escalas', 'Escalas e intervalos', 'escala', _blue, 'Intervalos, escalas mayores, menores, pentatónicas y arpegios.', [
    'intervalos',
    'escalas_mayores',
    'escalas_menores',
    'pentatonicas',
    'arpegios',
    'saltos',
  ]),
  AcademyCategory('resonancia', 'Resonancia y timbre', 'resonancia', _aqua, 'Explorar el color de tu voz.', [
    'resonancia',
    'timbre',
    'modificacion_vocalica',
  ]),
  AcademyCategory('articulacion', 'Articulación de boca y lengua', 'boca', _violet, 'Vocales claras y una boca libre.', [
    'vocal_a',
    'vocal_e',
    'vocal_i',
    'vocal_o',
    'vocal_u',
    'trans_vocalicas',
    'lengua',
    'mandibula',
    'labios',
  ]),
  AcademyCategory('diccion', 'Dicción y pronunciación', 'boca', _violet, 'Que se entienda cada palabra que cantás.', [
    'diccion',
    'agilidad_articulatoria',
  ]),
  AcademyCategory('melismas', 'Melismas', 'melisma', _pink, 'De 3 a 9 notas por sílaba, con ornamentos.', [
    'melisma',
    'melisma_penta',
    'melisma_saltos',
    'melisma_ritmico',
    'mordentes',
    'grupetos',
    'apoyaturas',
    'melisma_improv',
  ]),
  AcademyCategory('riffs', 'Riffs y runs vocales', 'runs', _amber, 'Frases rápidas de pop, soul, gospel y R&B.', [
    'riffs',
    'runs',
    'rnb_avanzado',
  ]),
  AcademyCategory('vibrato', 'Vibrato', 'vibrato', _violet, 'Reconocerlo, dejarlo aparecer y usarlo con intención.', [
    'vib_preparacion',
    'vib_reconocer',
    'vib_explorar',
    'vibrato',
    'vib_final',
    'tono_recto',
    'vib_alturas',
    'vib_expresivo',
  ]),
  AcademyCategory('glissandos', 'Glissandos y portamentos', 'glissando', _blue, 'Deslizar la voz sin cortes.', [
    'glissando',
    'gliss_desc',
    'gliss_combinado',
    'portamento',
    'sirenas',
  ]),
  AcademyCategory('legato', 'Legato y staccato', 'legato', _blue, 'Unir las notas o separarlas con precisión.', [
    'legato',
    'legato_puro',
    'staccato',
  ]),
  AcademyCategory('registros', 'Registros vocales', 'transiciones', _aqua, 'Explorar y unir las zonas de tu voz.', [
    'transiciones',
    'pasaje',
    'saltos_octava',
    'uniformidad',
  ]),
  AcademyCategory('pecho', 'Voz de pecho', 'pecho', _pink, 'El registro grave y medio.', ['pecho']),
  AcademyCategory('cabeza', 'Voz de cabeza', 'cabeza', _blue, 'El registro agudo y liviano.', ['cabeza']),
  AcademyCategory('falsete', 'Falsete', 'falsete', _violet, 'Agudo, aireado y liviano.', ['falsete']),
  AcademyCategory('mixta', 'Voz mixta', 'mixta', _violet, 'Unir pecho y cabeza.', ['mixta']),
  AcademyCategory('belting', 'Belting', 'belting', _amber, 'Intensidad brillante, de a poco.', [
    'belting',
    'belting_inter',
    'belting_avanzado',
  ]),
  AcademyCategory('twang', 'Twang', 'belting', _amber, 'Brillo y proyección con poco esfuerzo.', ['twang']),
  AcademyCategory('dinamicas', 'Dinámicas vocales', 'dinamicas', _pink, 'Piano, forte, crescendo y messa di voce.', [
    'dinamicas',
    'intensidades',
    'crescendo',
    'diminuendo',
    'messa_di_voce',
    'resistencia',
  ]),
  AcademyCategory('efectos', 'Voz raspada y efectos', 'raspada', _red, 'Educación y preparación segura.', [
    'raspada',
    'vocal_fry',
    'distorsion',
  ]),
  AcademyCategory('agilidad', 'Agilidad vocal', 'agilidad', _amber, 'Que la voz responda rápido y precisa.', ['agilidad']),
  AcademyCategory('interpretacion', 'Interpretación musical', 'fraseo', _violet, 'Fraseo, intención y estilos.', [
    'fraseo',
    'dinamica_expresiva',
    'articulacion_expresiva',
    'ornamentos',
    'baladas',
    'pop',
    'soul',
    'rnb',
    'rock',
    'gospel',
    'jazz',
    'clasico',
    'folclore',
  ]),
  AcademyCategory('melodias', 'Melodías para practicar', 'armonia', _gold, 'Melodías conocidas (de dominio público) para aplicar todo.', [
    'melodias_infantiles',
    'melodias_populares',
    'melodias_clasicas',
  ]),
  AcademyCategory('improvisacion', 'Improvisación vocal', 'ornamentos', _gold, 'Llamada y respuesta, motivos y pentatónica.', [
    'improvisacion',
  ]),
  AcademyCategory('armonizacion', 'Armonización y segundas voces', 'armonia', _pink, 'Cantar una segunda voz mientras suena la melodía.', [
    'armonia_terceras',
    'armonia_sextas',
    'armonia_partes',
  ]),
  AcademyCategory('oido', 'Entrenamiento auditivo', 'oido', _aqua, 'Reconocer intervalos y acordes de oído.', [], tool: AcademyTool.earTraining),
  AcademyCategory('microfono', 'Técnica de micrófono', 'microfono', _blue, 'Distancia, explosivas e intensidad.', ['microfono']),
  AcademyCategory('rutinas', 'Entrenamientos personalizados', 'rutina', _gold, 'Rutinas de 10 a 60 minutos según tu objetivo.', [], tool: AcademyTool.routines),
  AcademyCategory('profesor', 'Profesor vocal', 'fraseo', _violet, 'Preguntale cómo hacer cada técnica.', [], tool: AcademyTool.teacher),
  AcademyCategory('progreso', 'Progreso y estadísticas', 'progreso', _gold, 'Tu evolución, nivel y logros.', [], tool: AcademyTool.progress),
];

AcademyCategory? categoryOfTechnique(String techId) {
  for (final c in academyCategories) {
    if (c.techIds.contains(techId)) return c;
  }
  return null;
}

// ---------------------------------------------------------------------------
// Practicas guiadas reutilizables.

const _breath4 = GuidedDrill([
  _P('Inspirá por la nariz, expandiendo costillas', 4, _M.inhale),
  _P('Pausa cómoda, sin cerrar la garganta', 1, _M.hold),
  _P('Soltá el aire despacio y parejo', 6, _M.exhale),
]);

const _breath6 = GuidedDrill([
  _P('Inspirá profundo y tranquilo', 4, _M.inhale),
  _P('Pausa cómoda', 2, _M.hold),
  _P('Exhalá parejo', 10, _M.exhale),
], cycles: 4);

const _sss = GuidedDrill([
  _P('Inspirá sin subir los hombros', 4, _M.inhale),
  _P('Soltá con una "sss" suave y continua', 10, _M.exhale),
  _P('Descansá', 3, _M.rest),
]);

const _fff = GuidedDrill([
  _P('Inspirá tranquilo', 4, _M.inhale),
  _P('Soltá con "fff", como enfriando una sopa', 12, _M.exhale),
  _P('Descansá', 3, _M.rest),
]);

const _pulses = GuidedDrill([
  _P('Inspirá', 3, _M.inhale),
  _P('Pulsos cortos "s-s-s-s" desde la panza', 6, _M.exhale),
  _P('Descansá', 3, _M.rest),
], cycles: 5);

const _longShort = GuidedDrill([
  _P('Inspirá', 3, _M.inhale),
  _P('"sss" corta', 4, _M.exhale),
  _P('Inspirá', 3, _M.inhale),
  _P('"sss" larga', 12, _M.exhale),
  _P('Descansá', 3, _M.rest),
], cycles: 3);

const _sz = GuidedDrill([
  _P('Inspirá', 3, _M.inhale),
  _P('"sss" (solo aire)', 4, _M.exhale),
  _P('"zzz" (aire con voz), mismo flujo', 4, _M.sound),
  _P('Descansá', 3, _M.rest),
]);

const _posture = GuidedDrill([
  _P('Pies al ancho de la cadera, rodillas sueltas', 8, _M.move),
  _P('Hombros: subilos y dejalos caer', 6, _M.move),
  _P('Cabeza: decí "sí" y "no" muy suave', 8, _M.move),
  _P('Respirá sintiendo las costillas', 6, _M.inhale),
  _P('Soltá el aire relajando todo', 6, _M.exhale),
], cycles: 2);

const _postureSeated = GuidedDrill([
  _P('Sentado en el borde de la silla, pies apoyados', 8, _M.move),
  _P('Espalda larga sin ponerla rígida', 6, _M.move),
  _P('Inspirá hacia los costados', 4, _M.inhale),
  _P('Soltá con "fff"', 8, _M.exhale),
], cycles: 3);

const _thorax = GuidedDrill([
  _P('Manos en las costillas: inspirá y sentí cómo se abren', 4, _M.inhale),
  _P('Mantené la apertura sin apretar', 2, _M.hold),
  _P('Soltá con "sss" dejando que bajen despacio', 8, _M.exhale),
  _P('Estirá los brazos arriba y bajalos', 6, _M.move),
]);

const _jaw = GuidedDrill([
  _P('Masajeá suave delante de las orejas', 10, _M.move),
  _P('Dejá caer la mandíbula sin empujarla', 5, _M.move),
  _P('Decí "ya-ya-ya" con la mandíbula floja', 8, _M.sound),
  _P('Descansá', 3, _M.rest),
], cycles: 3);

const _tongue = GuidedDrill([
  _P('Punta de la lengua detrás de los dientes de abajo', 6, _M.move),
  _P('Sacá la lengua y llevala a cada lado', 8, _M.move),
  _P('"La-le-li-lo-lu" hablado, rápido y suelto', 8, _M.sound),
  _P('Descansá', 3, _M.rest),
], cycles: 3);

const _lips = GuidedDrill([
  _P('Labios en "u" (redondos) y en "i" (sonrisa)', 8, _M.move),
  _P('"Pa-ba-ma" hablado, preciso', 6, _M.sound),
  _P('Trino de labios suave "brrr"', 6, _M.sound),
  _P('Descansá', 3, _M.rest),
], cycles: 3);

const _fry = GuidedDrill([
  _P('Inspirá tranquilo', 3, _M.inhale),
  _P('Fry muy suave y grave, como una puerta que cruje (opcional)', 3, _M.sound),
  _P('Descansá: nada debe raspar ni doler', 6, _M.rest),
], cycles: 3);

const _micDrill = GuidedDrill([
  _P('Micrófono a un puño de la boca', 6, _M.move),
  _P('Decí "papá, bebé" girando apenas el micrófono (explosivas)', 8, _M.sound),
  _P('Para cantar fuerte, alejalo un poco', 6, _M.move),
  _P('Para cantar suave, acercalo', 6, _M.move),
], cycles: 2);

const _distEdu = GuidedDrill([
  _P('Leé: la distorsión no es un solo mecanismo', 8, _M.rest),
  _P('Quejido suave "ñee", sin fuerza', 5, _M.sound),
  _P('Respirá y soltá con "fff"', 8, _M.exhale),
  _P('Chequeá: ¿hay molestia? Si sí, pará', 5, _M.rest),
], cycles: 2);

const _vibListen = GuidedDrill([
  _P('Escuchá el ejemplo sin vibrato (arriba)', 6, _M.rest),
  _P('Escuchá el ejemplo con vibrato', 6, _M.rest),
  _P('Imaginá la ondulación sin cantar', 6, _M.rest),
], cycles: 2);

// ---------------------------------------------------------------------------
// Tecnicas nuevas.

const extraTechniques = <Technique>[
  // 1. RESPIRACION Y APOYO
  Technique(
    id: 'resp_costo',
    name: 'Respiración costodiafragmática',
    glyph: 'respiracion',
    color: _blue,
    objective: 'Inspirar con amplitud y sin tensión para tener aire disponible al cantar.',
    summary: 'Inspirar dejando que se expandan las costillas y la zona del abdomen, sin subir los hombros.',
    how: [
      'Inspirá por la nariz y sentí cómo se abren las costillas hacia los costados.',
      'Los hombros quedan quietos y el cuello libre.',
      'Soltá el aire de forma pareja, sin desinflarte de golpe.',
    ],
    notMeasured: 'El micrófono no mide el aire, el diafragma ni la presión: estas prácticas son guiadas con temporizador.',
    levels: [
      [_E.guided('Inhalación tranquila 4-1-6', 'Seguí el círculo: crece al inspirar y se achica al soltar.', _breath4)],
      [_E.guided('Expansión de costillas', 'Manos en las costillas para sentir la apertura.', _thorax)],
      [_E.guided('Ritmo respiratorio 4-2-10', 'La exhalación larga y pareja es el objetivo.', _breath6)],
    ],
  ),
  Technique(
    id: 'resp_exhalacion',
    name: 'Exhalación controlada',
    glyph: 'respiracion',
    color: _blue,
    objective: 'Soltar el aire de forma continua y regulada.',
    summary: 'Soltar el aire de a poco con "s" o "f", como entrenamiento para sostener frases.',
    how: ['Usá "sss" o "fff" suaves y continuas.', 'Que el sonido no se apague de golpe al final.'],
    notMeasured: 'La "s" y la "f" no tienen altura: la app marca el tiempo, no mide el aire.',
    levels: [
      [_E.guided('Exhalar con S', 'Una "sss" suave y pareja.', _sss), _E.guided('Exhalar con F', 'Como enfriando una sopa.', _fff)],
      [_E.guided('Pulsos suaves', 'Cada pulso nace de la panza, sin golpear la garganta.', _pulses)],
      [_E.guided('Secuencias cortas y largas', 'Administrá: la larga necesita más calma.', _longShort)],
    ],
  ),
  Technique(
    id: 'resp_aire_voz',
    name: 'Coordinación entre aire y voz',
    glyph: 'respiracion',
    color: _blue,
    objective: 'Que el sonido empiece y continúe sin golpes ni aire de más.',
    summary: 'Pasar del aire a la voz con el mismo flujo: de "s" a "z", inicios suaves y vocales sostenidas.',
    how: ['Alterná "sss" y "zzz" sin cambiar el flujo.', 'Empezá cada nota suave, sin golpe de garganta.'],
    measures: [TechMeasure.sustain],
    levels: [
      [_E.guided('Alternar S y Z', 'El aire sigue igual cuando aparece la voz.', _sz)],
      [_E('Comenzar una nota suavemente', _K.sostenerNota, [4], 3500, 'Empezá casi en un susurro y dejá que la nota crezca sola.')],
      [_E('Frase corta continua', _K.patronMelodico, [0, 2, 4, 5, 4, 2, 0], 700, 'Un solo aire, sin cortes entre notas.')],
    ],
  ),
  Technique(
    id: 'resp_fraseo',
    name: 'Fraseo respiratorio',
    glyph: 'fraseo',
    color: _blue,
    objective: 'Planificar dónde respirar para llegar entero al final de cada frase.',
    summary: 'Respirar en los lugares correctos: frases de 4 y 8 pulsos, respiraciones planificadas y frases unidas.',
    how: ['Respirá en la pausa ANTES de la frase, no a mitad.', 'Frases largas: inspirá un poco más y soltá más despacio.'],
    measures: [TechMeasure.sustain, TechMeasure.articulation],
    levels: [
      [_E('Frase de 4 pulsos', _K.patronMelodico, [0, 2, 4, 2], 900, 'Respirá en la pausa y cantá las 4 notas en un solo aire.')],
      [_E('Frase de 8 pulsos', _K.patronMelodico, [0, 2, 4, 5, 7, 5, 4, 2], 800, 'Ocho notas en un aire: dosificá desde el principio.')],
      [_E('Frases unidas', _K.patronMelodico, [0, 2, 4, 5, 7, 9, 7, 5, 4, 5, 4, 2, 0], 650, 'Una respiración rápida y silenciosa en la mitad.')],
    ],
  ),
  Technique(
    id: 'resp_postura',
    name: 'Coordinación postural',
    glyph: 'pecho',
    color: _blue,
    objective: 'Una postura cómoda y libre, nunca rígida.',
    summary: 'Alinear cabeza, cuello y hombros de forma cómoda para que el aire y la voz fluyan.',
    how: ['No es "pararse derecho y duro": buscá comodidad y libertad.', 'Rodillas sueltas, hombros caídos, cuello largo.'],
    notMeasured: 'La postura no se mide con el micrófono: es una práctica guiada.',
    levels: [
      [_E.guided('Postura de pie', 'Movimientos chicos y suaves.', _posture)],
      [_E.guided('Postura sentado', 'Sin apoyar la espalda en el respaldo.', _postureSeated)],
      [_E.guided('Movilidad torácica', 'Las costillas se mueven libres.', _thorax)],
    ],
  ),

  // 2. CALENTAMIENTO
  Technique(
    id: 'trino_labios',
    name: 'Trino de labios',
    glyph: 'calentamiento',
    color: _aqua,
    objective: 'Calentar con poco esfuerzo, equilibrando aire y voz.',
    summary: 'Hacer vibrar los labios ("brrr") mientras cantás: reduce el esfuerzo y equilibra aire y voz.',
    how: ['Labios sueltos; si cuesta, empujá suave las mejillas con los dedos.', 'El aire parejo mantiene el trino.'],
    levels: [
      [
        _E('Trino sobre una nota', _K.sostenerNota, [4], 3000, '"Brrr" parejo, sin cortarse.'),
        _E('Trino de 3 notas', _K.patronMelodico, [0, 2, 4, 2, 0], 900, 'Subí y bajá sin que se corte el trino.'),
      ],
      [_E('Trino de 5 notas', _K.patronMelodico, [0, 2, 4, 5, 7, 5, 4, 2, 0], 750, 'Mismo trino en todas las notas.')],
      [
        _E('Deslizamiento ascendente', _K.intervalos, [0, 12], 1800, 'Sirena hacia arriba en "brrr".'),
        _E('Deslizamiento descendente', _K.intervalos, [12, 0], 1800, 'Sirena hacia abajo, aflojando.'),
      ],
    ],
  ),
  Technique(
    id: 'trino_lengua',
    name: 'Trino de lengua',
    glyph: 'calentamiento',
    color: _aqua,
    objective: 'Soltar la lengua mientras la voz trabaja.',
    summary: 'Vibrar la lengua ("rrr") mientras cantás. Si no te sale, usá "brrr" o "vvv": sirven igual.',
    how: ['Punta de la lengua detrás de los dientes de arriba, suelta.', 'Alternativa: trino de labios o "vvv".'],
    levels: [
      [_E('Trino de lengua sobre una nota', _K.sostenerNota, [4], 3000, '"Rrr" suave; si no sale, "vvv".')],
      [_E('Escala suave en "rrr"', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 750, 'Lengua suelta en todas las notas.')],
      [_E('Patrón melódico en "rrr"', _K.patronMelodico, [0, 4, 7, 4, 2, 5, 9, 5, 0], 600, 'Coordiná la lengua con el patrón.')],
    ],
  ),
  Technique(
    id: 'humming',
    name: 'Humming',
    glyph: 'resonancia',
    color: _aqua,
    objective: 'Encontrar la resonancia con la boca cerrada.',
    summary: 'Cantar con "m", "n" o "ng": sentís la vibración en labios y nariz con muy poco esfuerzo.',
    how: ['"Mmm" con dientes separados y lengua relajada.', 'Buscá un cosquilleo en labios y nariz.'],
    levels: [
      [_E('Sonido M', _K.sostenerNota, [4], 3000, 'Labios cerrados sin apretar.'), _E('Sonido N', _K.sostenerNota, [2], 3000, 'La lengua toca detrás de los dientes.')],
      [_E('NG y deslizamientos', _K.intervalos, [0, 7, 0], 1500, '"Ng" como al final de "cantinga".')],
      [_E('De M a vocal abierta', _K.arpegios, [0, 4, 7, 4, 0], 1000, 'Empezá en "mmm" y abrí a "a" sin perder la vibración.')],
    ],
  ),
  Technique(
    id: 'semiocluidos',
    name: 'Ejercicios semiocluidos',
    glyph: 'resonancia',
    color: _aqua,
    objective: 'Cantar con menos esfuerzo gracias a una salida de aire parcialmente cerrada.',
    summary: 'Fonación con pajita, "v", "z" o trino: la boca semicerrada equilibra la presión y descansa la voz.',
    how: ['Con pajita: cantá a través de ella, sin inflar las mejillas.', 'Sin pajita: "vvv" o "zzz" suaves.'],
    levels: [
      [_E('Pajita sobre una nota', _K.sostenerNota, [4], 3500, 'Sonido suave y continuo por la pajita.')],
      [_E('Fonación con V en escala', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 800, '"Vvv" parejo en todas las notas.')],
      [_E('Continuidad con Z', _K.intervalos, [0, 7, 12, 7, 0], 1300, '"Zzz" deslizando, sin cortar.')],
    ],
  ),
  Technique(
    id: 'vocalizaciones',
    name: 'Vocalizaciones iniciales',
    glyph: 'calentamiento',
    color: _aqua,
    objective: 'Despertar toda la voz de forma progresiva.',
    summary: 'Notas, escalas de 3 y 5 y arpegios sencillos, subiendo y bajando de a poco.',
    how: ['Empezá en tu zona cómoda y subí de a medio tono.', 'Volumen medio, nada de fuerza.'],
    levels: [
      [_E('Escala de 3 notas', _K.escalas, [0, 2, 4, 2, 0], 900, 'En "ma", tranquilo.')],
      [_E('Escala de 5 notas', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 750, 'En "mi-a".')],
      [_E('Arpegio sencillo', _K.arpegios, [0, 4, 7, 12, 7, 4, 0], 800, 'Liviano en la nota de arriba.')],
    ],
  ),

  // 3. AFINACION
  Technique(
    id: 'imitacion',
    name: 'Imitación de notas',
    glyph: 'afinacion',
    color: _aqua,
    objective: 'Reproducir con la voz la nota que escuchás.',
    summary: 'El piano toca una nota y vos la cantás. La app te muestra la nota detectada y la diferencia en cents.',
    how: ['Escuchá la nota entera antes de cantar.', 'Si estás abajo, pensá la nota más arriba (y al revés).'],
    levels: [
      [_E('Una nota a la vez', _K.repetirNotas, [0, 4, 2, 0], 1500, 'Repetí la nota sin deslizar.')],
      [_E('Notas separadas', _K.repetirNotas, [0, 7, 3, 9, 5], 1300, 'Cada nota nueva, de una.')],
      [_E('Notas lejanas', _K.repetirNotas, [0, 10, 2, 12, 5, -3], 1200, 'Imaginá la nota antes de emitirla.')],
    ],
  ),
  Technique(
    id: 'notas_sostenidas',
    name: 'Notas sostenidas',
    glyph: 'respiracion',
    color: _aqua,
    objective: 'Mantener la altura estable de principio a fin.',
    summary: 'Sostener notas cómodas con distintas vocales, cuidando el inicio y el final.',
    how: ['Inicio suave y justo en la nota.', 'El final no se cae: terminá la nota afinada.'],
    measures: [TechMeasure.sustain],
    levels: [
      [_E('Nota cómoda sostenida', _K.sostenerNota, [4], 3500, 'Altura quieta, sin ondular.')],
      [_E('Dos vocales', _K.sostenerNota, [2, 5], 3500, 'Cambiá de vocal en la segunda sin mover la nota.')],
      [_E('Tres notas largas', _K.sostenerNota, [0, 4, 7], 4000, 'Inicio y final controlados en las tres.')],
    ],
  ),
  Technique(
    id: 'afin_ascendente',
    name: 'Afinación ascendente',
    glyph: 'transiciones',
    color: _aqua,
    objective: 'No quedar bajo al subir.',
    summary: 'Secuencias que suben de a poco. Al subir, la tendencia es quedar abajo: la pista te avisa.',
    how: ['Pensá cada nota "por arriba" al subir.', 'Más liviano a medida que subís.'],
    levels: [
      [_E('Subida por grados', _K.escalas, [0, 2, 4, 5, 7], 900, 'Cada escalón, justo.')],
      [_E('Subida por terceras', _K.patronMelodico, [0, 4, 2, 5, 4, 7, 5, 9], 700, 'Dos notas por escalón.')],
      [_E('Subida larga', _K.escalas, [0, 2, 4, 5, 7, 9, 11, 12, 14], 600, 'Liviano arriba, sin quedar bajo.')],
    ],
  ),
  Technique(
    id: 'afin_descendente',
    name: 'Afinación descendente',
    glyph: 'transiciones',
    color: _aqua,
    objective: 'No "caerse" de la nota al bajar.',
    summary: 'Secuencias que bajan. Al bajar la voz tiende a desinflarse y quedar abajo.',
    how: ['Mantené el brillo al bajar.', 'No relajes el apoyo en las notas graves.'],
    levels: [
      [_E('Bajada por grados', _K.escalas, [7, 5, 4, 2, 0], 900, 'Brillo hasta la última nota.')],
      [_E('Bajada por terceras', _K.patronMelodico, [12, 9, 11, 7, 9, 5, 7, 4], 700, 'Cada par afinado.')],
      [_E('Bajada larga', _K.escalas, [14, 12, 11, 9, 7, 5, 4, 2, 0], 600, 'Sin hundirte en las graves.')],
    ],
  ),
  Technique(
    id: 'solfeo',
    name: 'Solfeo cantado',
    glyph: 'fraseo',
    color: _aqua,
    objective: 'Cantar diciendo el nombre de las notas.',
    summary: 'Cantá Do, Re, Mi, Fa, Sol, La, Si con su nombre: une el oído con la lectura.',
    how: ['Decí el nombre de cada nota mientras la cantás.', 'Tocá "Ver notas" para ver cada nombre.'],
    levels: [
      [_E('Do-Re-Mi-Re-Do', _K.escalas, [0, 2, 4, 2, 0], 900, 'Nombrá cada nota.')],
      [_E('Escala completa en solfeo', _K.escalas, [0, 2, 4, 5, 7, 9, 11, 12, 11, 9, 7, 5, 4, 2, 0], 650, 'Do a Do y vuelta.')],
      [_E('Melodía con saltos', _K.patronMelodico, [0, 4, 7, 5, 9, 7, 4, 2, 0], 750, 'Do-Mi-Sol-Fa-La-Sol-Mi-Re-Do.')],
    ],
  ),

  // 4. ESCALAS E INTERVALOS
  Technique(
    id: 'intervalos',
    name: 'Intervalos',
    glyph: 'afinacion',
    color: _blue,
    objective: 'Cantar cada distancia entre dos notas con precisión.',
    summary: 'Segundas, terceras, cuartas, quintas, sextas, séptimas y octavas: escuchalos y cantalos.',
    how: ['Pensá la nota de llegada antes de saltar.', 'Practicá también el reconocimiento en "Entrenamiento auditivo".'],
    levels: [
      [
        _E('Segundas menor y mayor', _K.intervalos, [0, 1, 0, 2, 0], 1100, 'Distancias chiquitas: precisión fina.'),
        _E('Terceras menor y mayor', _K.intervalos, [0, 3, 0, 4, 0], 1100, 'La mayor suena "alegre", la menor "triste".'),
      ],
      [_E('Cuarta y quinta justas', _K.intervalos, [0, 5, 0, 7, 0], 1100, 'Como el comienzo de muchos himnos.')],
      [
        _E('Sextas y séptimas', _K.intervalos, [0, 8, 0, 9, 0, 10, 0, 11, 0], 1000, 'Saltos grandes, sin pasar por el medio.'),
        _E('Octava', _K.intervalos, [0, 12, 0], 1300, 'La misma nota, arriba.'),
      ],
    ],
  ),
  Technique(
    id: 'escalas_mayores',
    name: 'Escalas mayores',
    glyph: 'escala',
    color: _blue,
    objective: 'Cantar la escala mayor afinada en distintos tempos.',
    summary: 'Do-Re-Mi-Fa-Sol-La-Si-Do: de 3 notas a la escala completa, subiendo y bajando.',
    how: ['Cuidá los semitonos (Mi-Fa y Si-Do): son más cortos.', 'Primero lento, después más rápido.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('Mayor de 3 y de 5 notas', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 800, 'Parejo y ligado.')],
      [_E('Escala mayor completa', _K.escalas, [0, 2, 4, 5, 7, 9, 11, 12, 11, 9, 7, 5, 4, 2, 0], 600, 'Fa y Do agudo bien arriba.')],
      [_E('Escala mayor rápida', _K.escalas, [0, 2, 4, 5, 7, 9, 11, 12, 11, 9, 7, 5, 4, 2, 0], 330, 'Rápida y definida.')],
    ],
  ),
  Technique(
    id: 'escalas_menores',
    name: 'Escalas menores',
    glyph: 'escala',
    color: _violet,
    objective: 'Diferenciar las tres escalas menores al cantarlas.',
    summary: 'Menor natural, armónica (con la séptima elevada) y melódica (sube con 6ª y 7ª elevadas, baja natural).',
    how: ['La tercera es la que la hace "menor".', 'En la armónica, el salto de 6ª a 7ª es más grande.'],
    levels: [
      [_E('Menor natural', _K.escalas, [0, 2, 3, 5, 7, 8, 10, 12, 10, 8, 7, 5, 3, 2, 0], 650, 'Tercera, sexta y séptima bajas.')],
      [_E('Menor armónica', _K.escalas, [0, 2, 3, 5, 7, 8, 11, 12, 11, 8, 7, 5, 3, 2, 0], 650, 'El salto 8 → 11 suena "oriental".')],
      [_E('Menor melódica', _K.escalas, [0, 2, 3, 5, 7, 9, 11, 12, 10, 8, 7, 5, 3, 2, 0], 600, 'Sube con 6ª y 7ª altas, baja natural.')],
    ],
  ),
  Technique(
    id: 'pentatonicas',
    name: 'Pentatónicas',
    glyph: 'runs',
    color: _amber,
    objective: 'Dominar la escala base de los runs y la improvisación.',
    summary: 'Escalas de cinco notas, mayor y menor: la base del pop, el soul, el blues y el R&B.',
    how: ['Mayor: Do-Re-Mi-Sol-La. Menor: Do-Mib-Fa-Sol-Sib.', 'Patrones de 3, 5 y 7 notas.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('Pentatónica mayor (3 y 5)', _K.escalas, [0, 2, 4, 7, 9, 7, 4, 2, 0], 750, 'Sin Fa ni Si.')],
      [_E('Pentatónica menor', _K.escalas, [0, 3, 5, 7, 10, 12, 10, 7, 5, 3, 0], 600, 'El color del blues.')],
      [_E('Patrón de 7 notas', _K.patronMelodico, [12, 10, 7, 5, 7, 10, 7, 5, 3, 0], 380, 'Rápido y liviano.')],
    ],
  ),
  Technique(
    id: 'arpegios',
    name: 'Arpegios',
    glyph: 'runs',
    color: _blue,
    objective: 'Cantar las notas de los acordes con precisión.',
    summary: 'Tríadas mayores y menores y acordes de séptima (dominante, mayor 7 y menor 7).',
    how: ['Pensá el acorde entero antes de empezar.', 'Saltos limpios, sin deslizar.'],
    levels: [
      [
        _E('Tríada mayor', _K.arpegios, [0, 4, 7, 12, 7, 4, 0], 800, 'Do-Mi-Sol-Do.'),
        _E('Tríada menor', _K.arpegios, [0, 3, 7, 12, 7, 3, 0], 800, 'Do-Mib-Sol-Do.'),
      ],
      [_E('Séptima de dominante', _K.arpegios, [0, 4, 7, 10, 12, 10, 7, 4, 0], 700, 'Do-Mi-Sol-Sib: tensión que pide resolver.')],
      [
        _E('Mayor con séptima mayor', _K.arpegios, [0, 4, 7, 11, 12, 11, 7, 4, 0], 650, 'Do-Mi-Sol-Si: suave y jazzero.'),
        _E('Menor con séptima', _K.arpegios, [0, 3, 7, 10, 12, 10, 7, 3, 0], 650, 'Do-Mib-Sol-Sib.'),
      ],
    ],
  ),
  Technique(
    id: 'saltos',
    name: 'Saltos melódicos',
    glyph: 'escala',
    color: _blue,
    objective: 'Saltar intervalos grandes sin perder afinación ni comodidad.',
    summary: 'Terceras, cuartas, quintas, sextas y octavas dentro de tu rango cómodo.',
    how: ['Más liviano en la nota de arriba.', 'No "pases" por las notas del medio.'],
    levels: [
      [_E('Terceras y cuartas', _K.intervalos, [0, 4, 0, 5, 0], 1000, 'Saltos chicos y limpios.')],
      [_E('Quintas y sextas', _K.intervalos, [0, 7, 2, 9, 4, 11, 0], 900, 'Saltos encadenados.')],
      [_E('Octavas', _K.intervalos, [0, 12, 2, 14, 0], 1000, 'Arriba liviano, abajo apoyado.')],
    ],
  ),

  // 5. RESONANCIA Y TIMBRE
  Technique(
    id: 'timbre',
    name: 'Exploración tímbrica',
    glyph: 'resonancia',
    color: _aqua,
    objective: 'Escuchar cómo cambia el color de tu voz con la forma de la boca.',
    summary: 'Comparar vocales y configuraciones del tracto vocal: más oscuro, más brillante, más nasal.',
    how: ['Cantá la misma nota en "u", "o", "a", "e", "i" y escuchá el cambio de color.', 'No hay un color correcto: es exploración.'],
    notMeasured: 'El color (timbre) depende mucho del micrófono del celular: la app no lo califica.',
    levels: [
      [_E('Comparación de vocales', _K.sostenerNota, [4, 4, 4], 2500, 'Cambiá de vocal en cada nota: u, a, i.')],
      [_E('Oscuro → brillante', _K.patronMelodico, [0, 2, 4, 2, 0], 1100, 'Empezá en "o" oscura y terminá en "e" brillante.')],
      [_E('Configuraciones del tracto', _K.arpegios, [0, 4, 7, 4, 0], 1000, 'Probá sonrisa, labios en "u" y lengua adelante.')],
    ],
  ),
  Technique(
    id: 'modificacion_vocalica',
    name: 'Modificación vocálica',
    glyph: 'resonancia',
    color: _aqua,
    objective: 'Ajustar las vocales al subir para cantar más cómodo.',
    summary: 'Al subir, las vocales se "redondean" o abren un poco: "i" hacia "ü", "a" hacia "o".',
    how: ['Al subir, abrí un poco la boca en vertical.', 'Pensá una vocal más redonda en las notas altas.'],
    levels: [
      [_E('"A" que se redondea', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 800, 'En las de arriba, "a" con algo de "o".')],
      [_E('"I" que se abre', _K.arpegios, [0, 4, 7, 12, 7, 4, 0], 850, 'Arriba, "i" con algo de "ü".')],
      [_E('Arpegio amplio modificando', _K.arpegios, [0, 4, 7, 12, 16, 12, 7, 4, 0], 750, 'Modificá de a poco, sin cambiar el color de golpe.')],
    ],
  ),

  // 6. ARTICULACION
  Technique(
    id: 'vocal_a',
    name: 'Vocal A',
    glyph: 'boca',
    color: _violet,
    objective: 'Una "a" abierta y libre.',
    summary: 'La vocal más abierta: mandíbula suelta, lengua apoyada detrás de los dientes de abajo.',
    how: ['Mandíbula suelta, sin forzar la apertura.', 'Lengua ancha y relajada.'],
    levels: [
      [_E('"A" sostenida', _K.sostenerNota, [4], 3000, 'Abierta y relajada.')],
      [_E('Escala en "a"', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 750, 'Misma forma en todas las notas.')],
      [_E('Frase en "a"', _K.patronMelodico, [0, 4, 7, 9, 7, 4, 2, 0], 700, 'Que la "a" no se cierre arriba.')],
    ],
  ),
  Technique(
    id: 'vocal_e',
    name: 'Vocal E',
    glyph: 'boca',
    color: _violet,
    objective: 'Una "e" clara sin apretar.',
    summary: 'Vocal media y brillante: lengua un poco más alta, labios relajados.',
    how: ['Sonrisa leve, sin tensión.', 'La lengua toca los dientes de abajo.'],
    levels: [
      [_E('"E" sostenida', _K.sostenerNota, [4], 3000, 'Clara y adelante.')],
      [_E('"Me-me-me" en escala', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 700, 'Articulación limpia.')],
      [_E('Frase en "e"', _K.patronMelodico, [7, 5, 4, 5, 7, 9, 7, 4, 0], 650, 'Brillante sin volverse chillona.')],
    ],
  ),
  Technique(
    id: 'vocal_i',
    name: 'Vocal I',
    glyph: 'boca',
    color: _violet,
    objective: 'Una "i" brillante y libre.',
    summary: 'Vocal cerrada y brillante: lengua alta adelante. Ayuda a encontrar claridad.',
    how: ['No aprietes la mandíbula: "i" con boca algo abierta.', 'Arriba, abrila un poco hacia "ü".'],
    levels: [
      [_E('"I" sostenida', _K.sostenerNota, [4], 3000, 'Clara y suelta.')],
      [_E('"Mi" en arpegio', _K.arpegios, [0, 4, 7, 4, 0], 900, 'Coordinación limpia.')],
      [_E('Escala en "i"', _K.escalas, [0, 2, 4, 5, 7, 9, 11, 12, 11, 9, 7, 5, 4, 2, 0], 600, 'Clara en toda la escala.')],
    ],
  ),
  Technique(
    id: 'vocal_o',
    name: 'Vocal O',
    glyph: 'boca',
    color: _violet,
    objective: 'Redondear los labios sin tensión.',
    summary: 'Labios redondeados y espacio en la boca: un sonido más oscuro y redondo.',
    how: ['Labios en círculo, sin fruncirlos.', 'Espacio vertical en la boca.'],
    levels: [
      [_E('"O" sostenida', _K.sostenerNota, [4], 3000, 'Redonda y cómoda.')],
      [_E('"No-no-no" en escala', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 700, 'Labios redondos en todas.')],
      [_E('Frase en "o"', _K.patronMelodico, [0, 2, 4, 7, 4, 2, 0], 750, 'Sin oscurecer de más.')],
    ],
  ),
  Technique(
    id: 'vocal_u',
    name: 'Vocal U',
    glyph: 'boca',
    color: _violet,
    objective: 'Control tímbrico con la vocal más cerrada y oscura.',
    summary: 'Labios adelante y redondos: una vocal liviana que ayuda en los agudos.',
    how: ['Labios hacia adelante, como un beso suave.', 'Liviana: no la empujes.'],
    levels: [
      [_E('"U" sostenida', _K.sostenerNota, [4], 3000, 'Suave y continua.')],
      [_E('"U" en escala', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 750, 'Liviana y pareja.')],
      [_E('"U" hacia el agudo', _K.arpegios, [0, 4, 7, 12, 7, 4, 0], 850, 'Arriba más chica.')],
    ],
  ),
  Technique(
    id: 'trans_vocalicas',
    name: 'Transiciones vocálicas',
    glyph: 'legato',
    color: _violet,
    objective: 'Cambiar de vocal sin mover la nota ni cortar el sonido.',
    summary: 'A–E, E–I, I–O, O–U y secuencias completas sobre la misma línea de sonido.',
    how: ['Cambiá solo la forma de la boca, no la garganta.', 'El sonido no se corta entre vocales.'],
    measures: [TechMeasure.articulation],
    levels: [
      [_E('A–E y E–I', _K.sostenerNota, [4, 4], 2500, 'Cambiá de vocal a mitad de la nota.')],
      [_E('I–O y O–U', _K.patronMelodico, [4, 4, 2, 2, 0], 1000, 'Cada nota, una vocal nueva, todo ligado.')],
      [_E('A–E–I–O–U', _K.escalas, [0, 2, 4, 5, 7], 1000, 'Una vocal por nota, sin cortar.')],
    ],
  ),
  Technique(
    id: 'lengua',
    name: 'Movilidad lingual',
    glyph: 'boca',
    color: _violet,
    objective: 'Una lengua rápida y suelta.',
    summary: 'Sílabas LA-LE-LI-LO-LU, DA-DE-DI y NA-NE-NI para soltar la punta de la lengua.',
    how: ['La punta de la lengua trabaja; la mandíbula casi no se mueve.', 'Primero lento y preciso.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E.guided('Preparación de la lengua', 'Movimientos suaves, sin forzar.', _tongue)],
      [_E('"La-le-li-lo-lu" en escala', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 600, 'Una sílaba por nota.')],
      [_E('"Da-de-di" rápido', _K.escalas, [0, 2, 4, 5, 7, 9, 7, 5, 4, 2, 0], 400, 'Lengua rápida, mandíbula quieta.')],
    ],
  ),
  Technique(
    id: 'mandibula',
    name: 'Coordinación mandibular',
    glyph: 'boca',
    color: _violet,
    objective: 'Una mandíbula libre que acompaña sin rigidez.',
    summary: 'Apertura cómoda, movilidad natural y coordinación con la lengua, sin apretar.',
    how: ['La mandíbula "cuelga", no se empuja hacia abajo.', 'Si se pone rígida, masajeá y volvé a empezar.'],
    levels: [
      [_E.guided('Soltar la mandíbula', 'Despacio y sin dolor.', _jaw)],
      [_E('"Ya-ya-ya" en escala', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 650, 'Mandíbula floja.')],
      [_E('Vocales con apertura cómoda', _K.patronMelodico, [0, 4, 7, 4, 0], 900, 'Abrí solo lo necesario.')],
    ],
  ),
  Technique(
    id: 'labios',
    name: 'Movimiento de labios',
    glyph: 'boca',
    color: _violet,
    objective: 'Labios precisos en vocales y consonantes.',
    summary: 'Vocales redondeadas y no redondeadas, sílabas bilabiales (pa, ba, ma) y transiciones.',
    how: ['Labios activos pero sin tensión.', 'Exagerá un poco al principio.'],
    levels: [
      [_E.guided('Preparación de labios', 'Movimientos claros y suaves.', _lips)],
      [_E('"Pa-ba-ma" cantado', _K.repetirNotas, [0, 0, 0, 4, 4, 4], 600, 'Consonantes claras, nota estable.')],
      [_E('"U-i-u-i" ligado', _K.escalas, [0, 2, 4, 5, 7], 900, 'Redondo-sonrisa en cada nota.')],
    ],
  ),

  // 7. DICCION
  Technique(
    id: 'diccion',
    name: 'Dicción',
    glyph: 'boca',
    color: _violet,
    objective: 'Que la letra se entienda sin perder la línea de canto.',
    summary: 'Consonantes, sílabas rápidas, frases y trabalenguas cantados.',
    how: ['Consonantes cortas y precisas, vocales largas.', 'Trabalenguas: "Tres tristes tigres" en una nota, después cantado.'],
    measures: [TechMeasure.articulation],
    levels: [
      [_E('Consonantes en una nota', _K.repetirNotas, [4, 4, 4, 4], 700, '"Ta-ka-ta-ka" claro.')],
      [_E('"Tres tristes tigres" cantado', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 500, 'Una sílaba por nota.')],
      [_E('Sílabas rápidas', _K.escalas, [0, 2, 4, 5, 7, 9, 7, 5, 4, 2, 0], 330, '"Ta-ka-di-mi" rápido.')],
    ],
  ),
  Technique(
    id: 'agilidad_articulatoria',
    name: 'Agilidad articulatoria',
    glyph: 'agilidad',
    color: _violet,
    objective: 'Combinar sílabas rápidas y notas a distintos tempos.',
    summary: 'Sílabas, notas y tempos que aumentan: lengua, labios y voz coordinados.',
    how: ['Empezá en "Lento" y subí cuando todo salga claro.', 'La voz no se corta entre sílabas.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('"Bi-be-ba" en 3 notas', _K.patronMelodico, [0, 2, 4, 2, 0], 600, 'Una sílaba por nota.')],
      [_E('"Li-la-lu" en 5 notas', _K.patronMelodico, [0, 2, 4, 5, 7, 5, 4, 2, 0], 420, 'Rápido y claro.')],
      [_E('Sílabas en arpegio rápido', _K.arpegios, [0, 4, 7, 12, 7, 4, 0, 4, 7, 4, 0], 300, 'Máxima precisión.')],
    ],
  ),

  // 8. MELISMAS
  Technique(
    id: 'melisma_penta',
    name: 'Melismas pentatónicos',
    glyph: 'melisma',
    color: _pink,
    objective: 'Adornos sobre la pentatónica con cambios de dirección.',
    summary: 'Melismas sobre la escala pentatónica, con giros, saltos y cambios de dirección.',
    how: ['Primero la escala lenta; después el adorno.', 'Una sola vocal, sin "h" entre notas.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('Pentatónica de 5 notas', _K.patronMelodico, [9, 7, 4, 2, 0], 450, 'Bajada ligada.')],
      [_E('Cambio de dirección', _K.patronMelodico, [7, 9, 7, 4, 2, 4, 2, 0], 360, 'El giro arriba, claro.')],
      [_E('Pentatónica con saltos', _K.patronMelodico, [12, 9, 7, 9, 4, 7, 2, 4, 0], 300, 'Rápido y afinado.')],
    ],
  ),
  Technique(
    id: 'melisma_saltos',
    name: 'Melismas con saltos',
    glyph: 'melisma',
    color: _pink,
    objective: 'Combinar notas seguidas con saltos de 3ª, 4ª y 5ª.',
    summary: 'Melismas que mezclan grados conjuntos con saltos.',
    how: ['El salto sin deslizar.', 'Pensá el patrón en grupos.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('Con terceras', _K.patronMelodico, [0, 2, 4, 0, 4, 2, 0], 500, 'Salto de tercera limpio.')],
      [_E('Con cuartas', _K.patronMelodico, [0, 5, 4, 2, 7, 5, 4, 0], 400, 'Saltos encadenados.')],
      [_E('Con quintas', _K.patronMelodico, [0, 7, 5, 4, 9, 7, 5, 4, 2, 0], 330, 'Rápido y preciso.')],
    ],
  ),
  Technique(
    id: 'melisma_ritmico',
    name: 'Melismas rítmicos',
    glyph: 'melisma',
    color: _pink,
    objective: 'Dar forma rítmica al melisma: tresillos, semicorcheas, síncopas.',
    summary: 'Grupos de 3 (tresillos) y de 4 (semicorcheas), acentos y síncopas. Las notas repetidas alargan el sonido.',
    how: ['Contá los grupos: "1-2-3, 1-2-3" o "1-2-3-4".', 'Acentuá la primera de cada grupo.'],
    measures: [TechMeasure.agility],
    notMeasured: 'El ritmo se juzga sobre una grilla pareja: las notas repetidas representan notas más largas.',
    levels: [
      [_E('Tresillos', _K.patronMelodico, [0, 2, 4, 2, 4, 5, 4, 5, 7], 380, 'Grupos de 3, acento en la primera.')],
      [_E('Semicorcheas', _K.patronMelodico, [0, 2, 4, 5, 7, 5, 4, 2, 4, 5, 7, 9], 280, 'Grupos de 4, parejos.')],
      [_E('Síncopas', _K.patronMelodico, [0, 4, 4, 5, 7, 7, 5, 4, 2, 2, 0], 330, 'Las notas largas (repetidas) caen a contratiempo.')],
    ],
  ),
  Technique(
    id: 'mordentes',
    name: 'Mordentes',
    glyph: 'ornamentos',
    color: _gold,
    objective: 'Un adorno breve de ida y vuelta.',
    summary: 'Nota principal, la de al lado y vuelta, muy rápido: Do-Re-Do.',
    how: ['El adorno es liviano; la nota principal manda.', 'Aprendelo lento.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('Mordente superior lento', _K.patronMelodico, [0, 2, 0, 4, 5, 4], 450, 'Ida y vuelta clara.')],
      [_E('Mordente inferior', _K.patronMelodico, [4, 2, 4, 7, 5, 7], 350, 'Hacia abajo y vuelta.')],
      [_E('Mordentes encadenados', _K.patronMelodico, [0, 2, 0, 4, 5, 4, 7, 9, 7, 12], 280, 'Rápidos y afinados.')],
    ],
  ),
  Technique(
    id: 'grupetos',
    name: 'Grupetos',
    glyph: 'ornamentos',
    color: _gold,
    objective: 'Girar alrededor de una nota.',
    summary: 'Nota de arriba, principal, de abajo, principal: un giro elegante.',
    how: ['Pensá "arriba-nota-abajo-nota".', 'Liviano y afinado.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('Grupeto lento', _K.patronMelodico, [2, 0, -1, 0, 4], 450, 'Cada nota del giro clara.')],
      [_E('Grupeto en frase', _K.patronMelodico, [4, 5, 4, 2, 4, 7, 9, 7, 5, 7], 330, 'El giro integrado a la frase.')],
      [_E('Grupetos rápidos', _K.patronMelodico, [5, 4, 2, 4, 7, 9, 7, 5, 7, 12, 11, 9, 11, 12], 250, 'Rápido y liviano.')],
    ],
  ),
  Technique(
    id: 'apoyaturas',
    name: 'Apoyaturas',
    glyph: 'ornamentos',
    color: _gold,
    objective: 'Una nota adorno que "cae" a la principal.',
    summary: 'Una nota vecina antes de la nota principal, que se resuelve hacia ella.',
    how: ['La apoyatura se apoya y resuelve suave.', 'La resolución es más suave que la apoyatura.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('Apoyaturas superiores', _K.patronMelodico, [2, 0, 5, 4, 9, 7], 650, 'Cae un grado.')],
      [_E('Apoyaturas inferiores', _K.patronMelodico, [-1, 0, 3, 4, 6, 7], 550, 'Sube un semitono.')],
      [_E('Apoyaturas en frase', _K.patronMelodico, [4, 2, 5, 4, 7, 5, 4, 2, 2, 0], 450, 'Integradas y expresivas.')],
    ],
  ),
  Technique(
    id: 'melisma_improv',
    name: 'Improvisación de melismas',
    glyph: 'ornamentos',
    color: _pink,
    objective: 'Crear tus propios adornos sobre una progresión.',
    summary: 'Primero imitás modelos de melisma; después variás las notas sobre la misma base.',
    how: ['Usá las notas de la pentatónica: casi no fallan.', 'Empezá y terminá en la nota base.'],
    measures: [TechMeasure.agility],
    notMeasured: 'En la improvisación libre no hay una respuesta única: la app evalúa los modelos para imitar.',
    levels: [
      [_E('Modelo 1 (imitar)', _K.patronMelodico, [4, 2, 0, 2, 4, 7, 4], 420, 'Imitá y después probá cambiar una nota.')],
      [_E('Modelo 2 (imitar)', _K.patronMelodico, [9, 7, 4, 7, 9, 12, 9, 7, 4], 340, 'Variá el final a tu gusto.')],
      [_E('Modelo 3 (imitar)', _K.patronMelodico, [12, 10, 7, 10, 7, 5, 3, 5, 3, 0], 280, 'Base para improvisar.')],
    ],
  ),

  // 9. RIFFS Y RUNS
  Technique(
    id: 'riffs',
    name: 'Riffs vocales',
    glyph: 'runs',
    color: _amber,
    objective: 'Frases cortas y pegadizas para imitar.',
    summary: 'Pequeñas frases originales de 4 a 7 notas, para repetir y hacerlas tuyas.',
    how: ['Escuchá el riff varias veces antes de cantarlo.', 'Voz liviana; los riffs no se empujan.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('Riff "ye-eh"', _K.patronMelodico, [4, 7, 4, 2, 0], 450, 'Corto y claro.')],
      [_E('Riff soul', _K.patronMelodico, [7, 9, 7, 4, 2, 4, 0], 360, 'Giro marcado.')],
      [_E('Riff gospel', _K.patronMelodico, [12, 9, 10, 9, 7, 4, 5, 4, 0], 280, 'Rápido y preciso.')],
    ],
  ),
  Technique(
    id: 'rnb_avanzado',
    name: 'Melismas avanzados de R&B y soul',
    glyph: 'runs',
    color: _amber,
    objective: 'Combinar velocidad, pentatónica, saltos y cambios de dirección.',
    summary: 'Runs largos que combinan todo: velocidad, saltos, giros y articulación.',
    how: ['Dividilo en partes y practicá cada una en "Lento".', 'Uní las partes cuando cada una salga verde.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('Primera mitad', _K.patronMelodico, [12, 10, 7, 10, 12, 15], 380, 'Solo la primera parte.')],
      [_E('Segunda mitad', _K.patronMelodico, [12, 10, 7, 5, 3, 5, 3, 0], 320, 'La bajada.')],
      [_E('Run completo', _K.patronMelodico, [12, 10, 7, 10, 12, 15, 12, 10, 7, 5, 3, 5, 3, 0], 240, 'Todo unido, liviano.')],
    ],
  ),

  // 10. VIBRATO
  Technique(
    id: 'vib_preparacion',
    name: 'Preparación para el vibrato',
    glyph: 'vibrato',
    color: _violet,
    objective: 'Notas largas y libres, la base del vibrato.',
    summary: 'Notas sostenidas continuas y cómodas: el vibrato aparece cuando la voz está libre.',
    how: ['Sostené la nota relajada, sin buscar el vibrato.', 'Aire parejo y garganta suelta.'],
    measures: [TechMeasure.sustain],
    levels: [
      [_E('Nota libre de 3 s', _K.sostenerNota, [4], 3000, 'Sin forzar nada.')],
      [_E('Nota libre de 5 s', _K.sostenerNota, [5], 5000, 'Continuidad total.')],
      [_E('Dos notas largas', _K.sostenerNota, [2, 7], 4500, 'Ambas libres y estables.')],
    ],
  ),
  Technique(
    id: 'vib_reconocer',
    name: 'Reconocimiento del vibrato',
    glyph: 'vibrato',
    color: _violet,
    objective: 'Escuchar y ver la diferencia entre nota recta y vibrato.',
    summary: 'Ejemplos con y sin vibrato, con su curva de altura dibujada. El vibrato natural ondula unas 5 a 7 veces por segundo.',
    how: ['Escuchá los dos ejemplos de arriba y mirá sus curvas.', 'No hay que copiarlo todavía: solo reconocerlo.'],
    notMeasured: 'Esta lección es de escucha: no se puntúa.',
    levels: [
      [_E.guided('Escuchar con y sin vibrato', 'Usá los ejemplos de arriba.', _vibListen)],
      [_E('Nota recta (referencia)', _K.sostenerNota, [4], 3500, 'Cantá recta: así ves tu curva sin vibrato.')],
      [_E('Nota recta y soltar', _K.sostenerNota, [5], 4500, 'Recta al principio, libre al final.')],
    ],
  ),
  Technique(
    id: 'vib_explorar',
    name: 'Exploración de variaciones tonales',
    glyph: 'vibrato',
    color: _violet,
    objective: 'Sentir variaciones de altura pequeñas sin forzar.',
    summary: 'Pequeñas oscilaciones lentas entre dos notas vecinas, sin sacudir la mandíbula ni el abdomen.',
    how: ['Alterná suave entre dos notas muy cercanas.', 'Nunca muevas la mandíbula o la panza para "fabricar" vibrato.'],
    levels: [
      [_E('Oscilación lenta (semitono)', _K.patronMelodico, [4, 5, 4, 5, 4, 5, 4], 450, 'Suave, como una ola lenta.')],
      [_E('Oscilación media (tono)', _K.patronMelodico, [4, 6, 4, 6, 4, 6, 4, 6, 4], 280, 'Más rápido, igual de suave.')],
      [_E('De oscilación a nota libre', _K.sostenerNota, [4], 4500, 'Dejá que la ondulación aparezca sola.')],
    ],
  ),
  Technique(
    id: 'vib_final',
    name: 'Vibrato al final de frases',
    glyph: 'vibrato',
    color: _violet,
    objective: 'Dejar que el vibrato aparezca en las notas finales.',
    summary: 'Frases originales donde la última nota se alarga y se suelta en vibrato.',
    how: ['Las notas cortas, rectas; la final, libre.', 'Si no aparece, no pasa nada: no es un defecto.'],
    measures: [TechMeasure.vibrato],
    levels: [
      [_E('Frase corta + nota larga', _K.patronMelodico, [0, 2, 4, 4, 4, 4], 700, 'La nota final es larga: soltala.')],
      [_E('Frase de balada', _K.patronMelodico, [7, 5, 4, 2, 4, 4, 4, 4], 650, 'Final con vibrato natural.')],
      [_E('Frase con dos finales', _K.patronMelodico, [0, 4, 4, 4, 2, 5, 7, 7, 7], 600, 'Dos notas largas con vibrato.')],
    ],
  ),
  Technique(
    id: 'tono_recto',
    name: 'Tono recto y vibrato',
    glyph: 'vibrato',
    color: _violet,
    objective: 'Elegir cuándo cantar recto y cuándo con vibrato.',
    summary: 'Comparar notas con poca modulación y con vibrato, y pasar de una a otra a voluntad.',
    how: ['Recto: aire parejo, pensá una línea.', 'Vibrato: misma nota, soltá la garganta.'],
    measures: [TechMeasure.vibrato],
    levels: [
      [_E('Recta → vibrato', _K.sostenerNota, [4], 5000, 'Mitad recta, mitad con vibrato.')],
      [_E('Vibrato → recta', _K.sostenerNota, [5], 5000, 'Empezá con vibrato y enderezá.')],
      [_E('Alternar', _K.sostenerNota, [2, 7], 5000, 'Una recta, otra con vibrato.')],
    ],
  ),
  Technique(
    id: 'vib_alturas',
    name: 'Vibrato en diferentes alturas',
    glyph: 'vibrato',
    color: _violet,
    objective: 'Vibrato libre en graves, medios y agudos cómodos.',
    summary: 'Notas largas en distintas zonas de tu tesitura cómoda.',
    how: ['Arriba, más liviano para que el vibrato no se acelere.', 'Abajo, sin hundir la laringe.'],
    measures: [TechMeasure.vibrato],
    levels: [
      [_E('Zona media', _K.sostenerNota, [2, 4], 3500, 'Cómodo y libre.')],
      [_E('Media y aguda', _K.sostenerNota, [4, 9], 3500, 'Liviano arriba.')],
      [_E('Grave, media y aguda', _K.sostenerNota, [-3, 4, 11], 3500, 'Vibrato parejo en las tres.')],
    ],
  ),
  Technique(
    id: 'vib_expresivo',
    name: 'Vibrato expresivo',
    glyph: 'vibrato',
    color: _violet,
    objective: 'Usar el vibrato con intención en distintos estilos.',
    summary: 'Frases de balada, pop, soul y R&B donde el vibrato colorea la emoción.',
    how: ['Pop: vibrato corto al final.', 'Balada y soul: vibrato más presente en notas largas.'],
    measures: [TechMeasure.vibrato],
    levels: [
      [_E('Pop: final corto', _K.patronMelodico, [4, 4, 2, 0, 2, 2, 2], 650, 'Vibrato breve al final.')],
      [_E('Balada', _K.patronMelodico, [0, 4, 7, 9, 7, 7, 7, 7], 700, 'Nota final larga y libre.')],
      [_E('Soul', _K.patronMelodico, [7, 9, 7, 4, 7, 7, 7, 7], 600, 'Adorno + vibrato.')],
    ],
  ),

  // 11. GLISSANDOS
  Technique(
    id: 'gliss_desc',
    name: 'Glissando descendente',
    glyph: 'glissando',
    color: _blue,
    objective: 'Deslizar hacia abajo sin cortar.',
    summary: 'Deslizar desde una nota aguda hacia una grave pasando por todas las alturas.',
    how: ['Soltá el peso de a poco al bajar.', 'Sin escalones: una rampa.'],
    measures: [TechMeasure.glide, TechMeasure.breaks],
    levels: [
      [_E('Quinta hacia abajo', _K.intervalos, [7, 0], 2000, 'Rampa pareja.')],
      [_E('Octava hacia abajo', _K.intervalos, [12, 0], 2000, 'Sin cortes.')],
      [_E('Décima hacia abajo', _K.intervalos, [16, 0], 2200, 'Liviano arriba, apoyado abajo.')],
    ],
  ),
  Technique(
    id: 'gliss_combinado',
    name: 'Glissando combinado',
    glyph: 'glissando',
    color: _blue,
    objective: 'Subir y bajar deslizando en una misma secuencia.',
    summary: 'Deslizamientos ascendentes y descendentes encadenados.',
    how: ['Un solo aire para toda la secuencia.', 'La curva, como una ola.'],
    measures: [TechMeasure.glide, TechMeasure.breaks],
    levels: [
      [_E('Arriba y abajo (quinta)', _K.intervalos, [0, 7, 0], 1500, 'Ola pareja.')],
      [_E('Ola de dos picos', _K.intervalos, [0, 7, 2, 9, 0], 1300, 'Dos subidas, sin cortar.')],
      [_E('Ola amplia', _K.intervalos, [0, 12, 4, 16, 0], 1400, 'Amplia y liviana.')],
    ],
  ),
  Technique(
    id: 'portamento',
    name: 'Portamento',
    glyph: 'glissando',
    color: _blue,
    objective: 'Conectar notas expresivamente dentro de una frase.',
    summary: 'Un deslizamiento breve y expresivo hacia la nota siguiente, solo en algunos saltos.',
    how: ['Más corto que un glissando: llegás casi al final de la nota.', 'Usalo como adorno, no en todas las notas.'],
    measures: [TechMeasure.glide],
    levels: [
      [_E('Portamento de tercera', _K.patronMelodico, [0, 4, 2, 0], 900, 'Deslizá solo en el salto.')],
      [_E('Portamento de quinta', _K.patronMelodico, [0, 7, 5, 4, 2, 0], 850, 'Deslizá hacia la nota alta.')],
      [_E('Frase con portamentos', _K.patronMelodico, [0, 4, 7, 12, 9, 7, 4, 0], 750, 'Elegí dónde deslizar.')],
    ],
  ),
  Technique(
    id: 'sirenas',
    name: 'Sirenas vocales',
    glyph: 'glissando',
    color: _blue,
    objective: 'Explorar la continuidad entre las zonas de la voz.',
    summary: 'Deslizamientos suaves por todo tu rango cómodo, en "u" o "ng".',
    how: ['Suave y liviano: la sirena no se grita.', 'Si se quiebra, bajá el volumen.'],
    measures: [TechMeasure.glide, TechMeasure.breaks],
    levels: [
      [_E('Sirena corta', _K.intervalos, [0, 7, 0], 1700, 'Suave en "u".')],
      [_E('Sirena de octava', _K.intervalos, [0, 12, 0], 1800, 'En "ng".')],
      [_E('Sirena amplia', _K.intervalos, [-5, 12, -5], 2200, 'Todo el rango cómodo.')],
    ],
  ),

  // 12. LEGATO Y STACCATO
  Technique(
    id: 'legato_puro',
    name: 'Legato',
    glyph: 'legato',
    color: _blue,
    objective: 'Notas unidas sin cortes de sonido.',
    summary: 'Dos, tres notas, escalas, arpegios y frases completamente ligadas.',
    how: ['El aire no se detiene entre notas.', 'Pensá una línea continua.'],
    measures: [TechMeasure.articulation],
    levels: [
      [_E('Dos y tres notas ligadas', _K.patronMelodico, [0, 2, 0, 2, 4, 2, 0], 900, 'Sin cortar.')],
      [_E('Arpegio ligado', _K.arpegios, [0, 4, 7, 12, 7, 4, 0], 800, 'Ligado también en los saltos.')],
      [_E('Frase ligada', _K.patronMelodico, [0, 2, 4, 7, 9, 7, 4, 5, 4, 2, 0], 650, 'Una sola línea.')],
    ],
  ),
  Technique(
    id: 'staccato',
    name: 'Staccato',
    glyph: 'legato',
    color: _blue,
    objective: 'Notas cortas, separadas y afinadas.',
    summary: 'Notas repetidas, patrones cortos, escalas y alternancia con legato.',
    how: ['"Ja" corto desde la panza, sin golpear la garganta.', 'Cada nota afinada aunque sea corta.'],
    measures: [TechMeasure.articulation],
    levels: [
      [_E('Notas repetidas', _K.repetirNotas, [0, 0, 0, 4, 4, 4], 500, 'Cortas y parejas.', staccato: true)],
      [_E('Escala en staccato', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 450, 'Separadas y afinadas.', staccato: true)],
      [_E('Arpegio en staccato', _K.arpegios, [0, 4, 7, 12, 7, 4, 0], 380, 'Como una risa.', staccato: true)],
    ],
  ),

  // 13. REGISTROS
  Technique(
    id: 'pasaje',
    name: 'Pasaje vocal',
    glyph: 'transiciones',
    color: _aqua,
    objective: 'Atravesar la zona de transición de a poco.',
    summary: 'Ejercicios progresivos alrededor de tu zona de cambio. La terminología de registros varía entre escuelas.',
    how: ['Al llegar a la zona de cambio, achicá la voz.', 'Vocales cerradas ("u", "i") ayudan.'],
    measures: [TechMeasure.breaks],
    bias: 2,
    notMeasured: 'La app detecta quiebres de afinación, pero no puede saber qué mecanismo interno usás.',
    levels: [
      [_E('Cinco notas en la zona de cambio', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 800, '"U" liviana.')],
      [_E('Octava por el pasaje', _K.arpegios, [0, 4, 7, 12, 7, 4, 0], 800, 'Achicá al subir.')],
      [_E('Escala amplia', _K.escalas, [0, 2, 4, 5, 7, 9, 11, 12, 14, 12, 11, 9, 7, 5, 4, 2, 0], 550, 'Sin escalón.')],
    ],
  ),
  Technique(
    id: 'saltos_octava',
    name: 'Saltos de octava',
    glyph: 'transiciones',
    color: _aqua,
    objective: 'Saltos amplios sin esfuerzo de más.',
    summary: 'Saltar una octava arriba y abajo sin empujar la nota aguda.',
    how: ['La nota aguda es más chica, no más fuerte.', 'Pensá la nota de arriba antes de saltar.'],
    measures: [TechMeasure.breaks],
    levels: [
      [_E('Octava lenta', _K.intervalos, [0, 12, 0], 1400, 'Arriba liviano.')],
      [_E('Octavas encadenadas', _K.intervalos, [0, 12, 2, 14, 0], 1100, 'Sin deslizar.')],
      [_E('Octava + arpegio', _K.arpegios, [0, 12, 7, 4, 0, 12, 0], 700, 'Rápido y limpio.')],
    ],
  ),
  Technique(
    id: 'uniformidad',
    name: 'Uniformidad tímbrica',
    glyph: 'transiciones',
    color: _aqua,
    objective: 'Que tu voz suene continua en distintas alturas.',
    summary: 'Escalas y arpegios buscando que el color y el volumen no cambien de golpe entre zonas.',
    how: ['Escuchá que no haya "dos voces" distintas.', 'Bajá el volumen en la zona de cambio.'],
    measures: [TechMeasure.dynamics, TechMeasure.breaks],
    notMeasured: 'El color depende del micrófono: la app mide volumen parejo y quiebres.',
    levels: [
      [_E('Escala pareja', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 800, 'Mismo volumen en todas.')],
      [_E('Arpegio parejo', _K.arpegios, [0, 4, 7, 12, 7, 4, 0], 800, 'Sin cambio brusco arriba.')],
      [_E('Escala amplia pareja', _K.escalas, [0, 2, 4, 5, 7, 9, 11, 12, 11, 9, 7, 5, 4, 2, 0], 600, 'Una sola voz.')],
    ],
  ),

  // 18. BELTING
  Technique(
    id: 'belting_inter',
    name: 'Belting intermedio',
    glyph: 'belting',
    color: _amber,
    objective: 'Frases belt cortas con coordinación y comodidad.',
    summary: 'Frases originales con vocales brillantes, siempre dentro de tu zona cómoda.',
    how: ['Partí de la voz hablada fuerte.', 'Si raspa, bajá un tono.'],
    measures: [TechMeasure.dynamics],
    bias: 2,
    safety: 'El belting cansa rápido: pocas repeticiones, agua y pausas. Pará ante cualquier molestia.',
    notMeasured: 'La app mide afinación y volumen, pero no si apretás la garganta.',
    levels: [
      [_E('"Hey, yeah"', _K.patronMelodico, [0, 4, 4, 2, 0], 850, 'Brillante y corto.')],
      [_E('Frase "oh, yeah"', _K.patronMelodico, [4, 7, 7, 5, 4, 2], 800, 'Intensa y cómoda.')],
      [_E('Frase con nota larga', _K.patronMelodico, [4, 7, 9, 9, 9, 7, 4], 700, 'Sostené sin empujar.')],
    ],
  ),
  Technique(
    id: 'belting_avanzado',
    name: 'Belting avanzado',
    glyph: 'belting',
    color: _amber,
    objective: 'Frases belt más largas con progresión prudente.',
    summary: 'Repertorio de práctica original. No hace falta llegar a notas ni volúmenes extremos.',
    how: ['Calentá antes siempre.', 'Menos es más: intensidad cómoda.'],
    measures: [TechMeasure.dynamics],
    bias: 2,
    safety: 'Técnica exigente: hacela con la voz caliente, pocas repeticiones y pará ante dolor, ardor o ronquera. Ideal con un profesor.',
    notMeasured: 'La app mide afinación y volumen, pero no si apretás la garganta.',
    levels: [
      [_E('Frase de musical', _K.patronMelodico, [0, 4, 7, 9, 7, 7, 4], 750, 'Brillo sin grito.')],
      [_E('Frase gospel', _K.patronMelodico, [4, 7, 9, 12, 9, 7, 9, 7], 650, 'Intensa y afinada.')],
      [_E('Frase larga', _K.patronMelodico, [0, 4, 7, 9, 12, 12, 9, 7, 4, 0], 600, 'Administrá el aire.')],
    ],
  ),

  // 19. TWANG
  Technique(
    id: 'twang',
    name: 'Twang',
    glyph: 'belting',
    color: _amber,
    objective: 'Un sonido brillante que proyecta con poco esfuerzo.',
    summary: 'Una cualidad brillante y algo nasal (como el "ñee" de un pato o de una bruja de cuento).',
    how: ['Imitá un "ñee" suave, sin fuerza.', 'Es brillo, no volumen.'],
    notMeasured: 'El brillo (twang) depende del micrófono: la app mide la afinación.',
    levels: [
      [_E('"Ñee" en una nota', _K.sostenerNota, [4], 2500, 'Brillante y liviano.')],
      [_E('"Ñee" en 5 notas', _K.patronMelodico, [0, 2, 4, 2, 0], 900, 'Mismo brillo en todas.')],
      [_E('Twang a vocal abierta', _K.arpegios, [0, 4, 7, 4, 0], 950, 'De "ñee" a "ea" sin perder brillo.')],
    ],
  ),

  // 20. DINAMICAS
  Technique(
    id: 'intensidades',
    name: 'Control de intensidad',
    glyph: 'dinamicas',
    color: _pink,
    objective: 'Cantar piano, mezzopiano, mezzoforte y forte cómodo.',
    summary: 'La misma frase a distintos volúmenes, sin que cambie la afinación.',
    how: ['El volumen sale del aire, no de la garganta.', 'Misma distancia al micrófono siempre.'],
    measures: [TechMeasure.dynamics],
    notMeasured: 'El micrófono del celular puede emparejar el volumen: el rango es aproximado.',
    levels: [
      [_E('Piano (suave)', _K.patronMelodico, [0, 2, 4, 2, 0], 900, 'Suave pero con sonido, no susurro.')],
      [_E('Mezzoforte', _K.patronMelodico, [0, 2, 4, 5, 4, 2, 0], 850, 'Volumen de conversación animada.')],
      [_E('Forte cómodo', _K.patronMelodico, [0, 4, 7, 4, 0], 900, 'Fuerte sin empujar.')],
    ],
  ),
  Technique(
    id: 'crescendo',
    name: 'Crescendo',
    glyph: 'dinamicas',
    color: _pink,
    objective: 'Crecer de forma progresiva.',
    summary: 'Aumentar el volumen de a poco en una nota, sin que suba la afinación.',
    how: ['Empezá muy suave.', 'Crecé parejo hasta el final.'],
    measures: [TechMeasure.dynamics],
    levels: [
      [_E('Crescendo de 3 s', _K.sostenerNota, [4], 3000, 'Suave → medio.', dyn: DynShape.cresc)],
      [_E('Crescendo de 5 s', _K.sostenerNota, [5], 5000, 'Suave → fuerte cómodo.', dyn: DynShape.cresc)],
      [_E('Crescendo agudo', _K.sostenerNota, [9], 5000, 'Crecé sin que la nota suba.', dyn: DynShape.cresc)],
    ],
  ),
  Technique(
    id: 'diminuendo',
    name: 'Diminuendo',
    glyph: 'dinamicas',
    color: _pink,
    objective: 'Apagar de a poco sin perder la nota.',
    summary: 'Reducir el volumen progresivamente, sin que la afinación caiga.',
    how: ['Empezá firme.', 'Apagá con el aire, la nota sigue en su lugar.'],
    measures: [TechMeasure.dynamics],
    levels: [
      [_E('Diminuendo de 3 s', _K.sostenerNota, [4], 3000, 'Medio → suave.', dyn: DynShape.dim)],
      [_E('Diminuendo de 5 s', _K.sostenerNota, [5], 5000, 'Fuerte cómodo → casi susurro.', dyn: DynShape.dim)],
      [_E('Diminuendo agudo', _K.sostenerNota, [9], 5000, 'Que no se caiga la afinación.', dyn: DynShape.dim)],
    ],
  ),
  Technique(
    id: 'messa_di_voce',
    name: 'Messa di voce',
    glyph: 'dinamicas',
    color: _pink,
    objective: 'Suave → fuerte → suave en una misma nota.',
    summary: 'La técnica clásica de control: crecer y apagar en una nota sostenida, dentro de tu zona cómoda.',
    how: ['Dividí la nota en dos mitades: crecer y apagar.', 'La afinación queda quieta todo el tiempo.'],
    measures: [TechMeasure.dynamics],
    levels: [
      [_E('Messa corta', _K.sostenerNota, [4], 4000, 'Suave-fuerte-suave.', dyn: DynShape.messa)],
      [_E('Messa media', _K.sostenerNota, [5], 6000, 'Más amplia.', dyn: DynShape.messa)],
      [_E('Messa larga', _K.sostenerNota, [7], 8000, 'Lenta y controlada.', dyn: DynShape.messa)],
    ],
  ),
  Technique(
    id: 'resistencia',
    name: 'Resistencia y continuidad vocal',
    glyph: 'dinamicas',
    color: _pink,
    objective: 'Cantar frases más largas con pausas y recuperación.',
    summary: 'Fraseo progresivo: más frases seguidas, siempre con descansos. Nunca se premia el esfuerzo excesivo.',
    how: ['Descansá entre ejercicios.', 'Si la voz se cansa, terminá por hoy.'],
    measures: [TechMeasure.sustain],
    safety: 'La resistencia se construye de a poco. Ante cansancio, ardor o ronquera, pará y descansá la voz.',
    levels: [
      [_E('Frases medias', _K.patronMelodico, [0, 2, 4, 5, 7, 5, 4, 2, 0], 800, 'Un aire por frase.')],
      [_E('Frases largas', _K.escalas, [0, 2, 4, 5, 7, 9, 11, 12, 11, 9, 7, 5, 4, 2, 0], 700, 'Respirá en la pausa.')],
      [_E('Nota larga + frase', _K.sostenerNota, [4, 7], 5000, 'Dos notas largas seguidas.')],
    ],
  ),

  // 21. EFECTOS
  Technique(
    id: 'vocal_fry',
    name: 'Vocal fry',
    glyph: 'raspada',
    color: _red,
    objective: 'Conocer el fry de forma breve y sin esfuerzo (opcional).',
    summary: 'Un sonido grave y "crujiente", muy relajado. Práctica breve y opcional.',
    how: ['Muy suave, casi sin aire.', 'Si raspa, duele o cuesta, no lo hagas.'],
    safety: 'El fry es opcional y breve. Nunca lo fuerces ni lo hagas fuerte. Ante molestia, pará.',
    notMeasured: 'El fry no tiene una altura estable: la app solo guía el tiempo.',
    levels: [
      [_E.guided('Fry suave (opcional)', 'Breve y relajado.', _fry)],
      [_E.guided('Fry a vocal', 'Del fry pasá a una "a" suave.', _fry)],
      [_E.guided('Fry en ataque de frase', 'Solo como color, muy breve.', _fry)],
    ],
  ),
  Technique(
    id: 'distorsion',
    name: 'Distorsión vocal (educación)',
    glyph: 'raspada',
    color: _red,
    objective: 'Entender los recursos de distorsión y su preparación segura.',
    summary: 'La distorsión estilística no es un único mecanismo: hay distintos recursos (ruido de aire, estructuras por encima de las cuerdas, fry). Se aprende con un profesor especializado.',
    how: [
      'Primero dominá el apoyo, el twang y la voz limpia.',
      'Nunca aprietes ni frotes la garganta para "raspar".',
      'Buscá enseñanza especializada para avanzar.',
    ],
    safety: 'La app no enseña maniobras de compresión ni fricción. Ante dolor, ardor, ronquera o pérdida de voz, pará y consultá a un profesional.',
    notMeasured: 'La textura no se puede evaluar con el micrófono del celular.',
    levels: [
      [_E.guided('Preparación segura', 'Lectura y chequeo corporal.', _distEdu)],
      [_E('Twang de base', _K.patronMelodico, [0, 2, 4, 2, 0], 1000, '"Ñee" limpio: la base de muchos efectos.')],
      [_E('Acentos limpios', _K.patronMelodico, [7, 10, 12, 10, 7], 800, 'Intención sin textura forzada.')],
    ],
  ),

  // 23. INTERPRETACION
  Technique(
    id: 'dinamica_expresiva',
    name: 'Dinámica expresiva',
    glyph: 'dinamicas',
    color: _violet,
    objective: 'Usar el volumen para contar una historia.',
    summary: 'Cambios de intensidad al servicio de la frase: crecer hacia el clímax y cerrar suave.',
    how: ['Decidí dónde está el punto más alto de la frase.', 'Crecé hacia él y relajá después.'],
    measures: [TechMeasure.dynamics],
    levels: [
      [_E('Frase que crece', _K.patronMelodico, [0, 2, 4, 5, 7], 850, 'Cada nota un poco más.')],
      [_E('Frase con clímax', _K.patronMelodico, [0, 2, 4, 7, 9, 7, 4, 2, 0], 750, 'Arriba en el 9, suave al final.')],
      [_E('Frase en ola', _K.patronMelodico, [0, 4, 7, 4, 2, 5, 9, 5, 0], 700, 'Dos crecimientos.')],
    ],
  ),
  Technique(
    id: 'articulacion_expresiva',
    name: 'Articulación expresiva',
    glyph: 'legato',
    color: _violet,
    objective: 'Cambiar la duración y el ataque de los sonidos según la frase.',
    summary: 'Mezclar ligado y separado, notas cortas y largas, para dar carácter.',
    how: ['Ligado para lo tierno, separado para lo rítmico.', 'Exagerá al practicar.'],
    measures: [TechMeasure.articulation],
    levels: [
      [_E('Ligado tierno', _K.patronMelodico, [4, 2, 0, 2, 4, 4], 800, 'Todo unido.')],
      [_E('Separado rítmico', _K.patronMelodico, [0, 0, 4, 4, 7, 7, 4], 450, 'Notas cortas.', staccato: true)],
      [_E('Mezcla', _K.patronMelodico, [0, 2, 4, 7, 7, 7, 4, 2, 0], 550, 'Ligado al subir, separado arriba.')],
    ],
  ),
  Technique(
    id: 'baladas',
    name: 'Interpretación de baladas',
    glyph: 'fraseo',
    color: _violet,
    objective: 'Legato, fraseo, dinámicas y vibrato expresivo.',
    summary: 'Frases lentas y ligadas, con notas sostenidas y finales con vibrato.',
    how: ['Ligado y con intención.', 'Las notas largas, libres.'],
    measures: [TechMeasure.articulation, TechMeasure.vibrato],
    levels: [
      [_E('Frase de balada 1', _K.patronMelodico, [0, 2, 4, 4, 2, 0, 0], 850, 'Ligada y suave.')],
      [_E('Frase de balada 2', _K.patronMelodico, [4, 7, 9, 7, 5, 4, 4, 4], 750, 'Final libre.')],
      [_E('Frase de balada 3', _K.patronMelodico, [0, 4, 7, 12, 11, 9, 7, 7, 7], 700, 'Clímax y final con vibrato.')],
    ],
  ),
  Technique(
    id: 'pop',
    name: 'Interpretación pop',
    glyph: 'fraseo',
    color: _pink,
    objective: 'Afinación precisa, articulación clara y melodías pegadizas.',
    summary: 'Frases cortas, afinadas y rítmicas, con variaciones tímbricas sutiles.',
    how: ['Afinación limpia y notas cortas.', 'Hablá la letra con ritmo.'],
    measures: [TechMeasure.articulation],
    levels: [
      [_E('Gancho pop 1', _K.patronMelodico, [4, 4, 2, 0, 2, 4], 600, 'Rítmico y claro.')],
      [_E('Gancho pop 2', _K.patronMelodico, [7, 7, 9, 7, 4, 2, 4], 550, 'Pegadizo.')],
      [_E('Gancho pop 3', _K.patronMelodico, [0, 4, 7, 9, 7, 4, 2, 4, 0], 480, 'Con energía.')],
    ],
  ),
  Technique(
    id: 'soul',
    name: 'Interpretación soul',
    glyph: 'melisma',
    color: _amber,
    objective: 'Melismas, dinámicas y ornamentación con alma.',
    summary: 'Frases con adornos, cambios de volumen y mucha intención.',
    how: ['Adornos livianos sobre la pentatónica.', 'Cantá la emoción, no solo las notas.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('Frase soul 1', _K.patronMelodico, [7, 9, 7, 4, 2, 0], 500, 'Giro inicial.')],
      [_E('Frase soul 2', _K.patronMelodico, [12, 9, 7, 9, 7, 4, 7, 4, 0], 400, 'Adorno en el medio.')],
      [_E('Frase soul 3', _K.patronMelodico, [12, 10, 9, 7, 9, 7, 4, 3, 2, 0], 330, 'Expresiva y rápida.')],
    ],
  ),
  Technique(
    id: 'rnb',
    name: 'Interpretación R&B',
    glyph: 'runs',
    color: _amber,
    objective: 'Runs, riffs, síncopas y agilidad.',
    summary: 'Frases rítmicas con runs rápidos y notas sincopadas.',
    how: ['Liviano y rítmico.', 'Los runs, primero lentos.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('Frase R&B 1', _K.patronMelodico, [4, 7, 4, 2, 0, 0], 450, 'Síncopa al final.')],
      [_E('Frase R&B 2', _K.patronMelodico, [9, 7, 4, 7, 9, 12, 9, 7], 350, 'Run con vuelta.')],
      [_E('Frase R&B 3', _K.patronMelodico, [12, 10, 7, 5, 7, 10, 7, 5, 3, 0], 270, 'Rápido y afinado.')],
    ],
  ),
  Technique(
    id: 'rock',
    name: 'Interpretación rock',
    glyph: 'belting',
    color: _red,
    objective: 'Proyección cómoda, articulación e intensidad expresiva.',
    summary: 'Frases intensas y rítmicas, sin raspar la garganta.',
    how: ['Intensidad desde el apoyo, no desde el cuello.', 'La textura áspera, solo con un profesor.'],
    measures: [TechMeasure.dynamics],
    safety: 'Cantar rock no requiere dañar la voz: si raspa o duele, bajá el volumen y el tono.',
    levels: [
      [_E('Riff rock 1', _K.patronMelodico, [0, 3, 5, 3, 0], 650, 'Rítmico y firme.')],
      [_E('Riff rock 2', _K.patronMelodico, [7, 10, 7, 5, 3, 5, 0], 550, 'Con energía.')],
      [_E('Frase rock', _K.patronMelodico, [0, 3, 5, 7, 10, 12, 10, 7], 500, 'Intensa y cómoda.')],
    ],
  ),
  Technique(
    id: 'gospel',
    name: 'Interpretación gospel',
    glyph: 'runs',
    color: _gold,
    objective: 'Melismas, respuestas melódicas y expresividad.',
    summary: 'Frases con adornos, llamadas y respuestas, y mucha energía positiva.',
    how: ['Respondé la frase del piano.', 'Adornos con alegría, nunca forzados.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('Llamada gospel', _K.patronMelodico, [0, 4, 7, 9, 7], 600, 'Energía y afinación.')],
      [_E('Respuesta con adorno', _K.patronMelodico, [9, 7, 9, 7, 4, 2, 0], 420, 'Adorno al principio.')],
      [_E('Run gospel', _K.patronMelodico, [12, 9, 10, 9, 7, 4, 5, 4, 2, 0], 300, 'Rápido y brillante.')],
    ],
  ),
  Technique(
    id: 'jazz',
    name: 'Interpretación jazz',
    glyph: 'fraseo',
    color: _blue,
    objective: 'Swing, scat, síncopas e improvisación.',
    summary: 'Frases con swing (notas largas-cortas), sílabas de scat ("dú-ba-dí") y notas de color.',
    how: ['Scat: sílabas como "dú-ba-dí-ba".', 'Pensá en un instrumento de viento.'],
    measures: [TechMeasure.agility],
    levels: [
      [_E('Scat "dú-ba"', _K.patronMelodico, [0, 4, 7, 9, 7, 4], 500, 'Sílabas sueltas.')],
      [_E('Línea con séptima', _K.patronMelodico, [0, 4, 7, 10, 9, 7, 4, 2, 0], 420, 'Color de jazz.')],
      [_E('Bebop corto', _K.patronMelodico, [12, 11, 10, 9, 7, 4, 7, 4, 2, 0], 300, 'Cromático y ágil.')],
    ],
  ),
  Technique(
    id: 'clasico',
    name: 'Introducción al canto clásico',
    glyph: 'resonancia',
    color: _violet,
    objective: 'Legato, coordinación respiratoria, vocales y dinámicas.',
    summary: 'Frases lentas, vocales puras y legato continuo: la base del canto lírico.',
    how: ['Vocales puras y redondas.', 'Legato perfecto, sin cortes.'],
    measures: [TechMeasure.articulation, TechMeasure.sustain],
    levels: [
      [_E('Vocalizo en "a"', _K.escalas, [0, 2, 4, 5, 7, 5, 4, 2, 0], 900, 'Legato puro.')],
      [_E('Frase lírica', _K.patronMelodico, [0, 4, 7, 12, 11, 9, 7, 5, 4], 850, 'Vocales redondas.')],
      [_E('Vocalizo largo', _K.patronMelodico, [0, 4, 7, 12, 7, 4, 0, 2, 4, 5, 4, 2, 0], 700, 'Una sola línea.')],
    ],
  ),
  Technique(
    id: 'folclore',
    name: 'Interpretación folclórica',
    glyph: 'fraseo',
    color: _gold,
    objective: 'Frases originales inspiradas en distintas tradiciones.',
    summary: 'Melodías originales de aire folclórico (zamba, huayno, copla): fraseo natural y voz hablada.',
    how: ['Cantá como contando una historia.', 'La palabra manda.'],
    measures: [TechMeasure.articulation],
    levels: [
      [_E('Aire de zamba', _K.patronMelodico, [4, 5, 7, 5, 4, 2, 0], 700, 'Fraseo amplio.')],
      [_E('Aire de huayno', _K.patronMelodico, [0, 3, 5, 7, 5, 3, 0, 0], 480, 'Pentatónico y rítmico.')],
      [_E('Aire de copla', _K.patronMelodico, [7, 8, 7, 5, 4, 5, 4, 2, 0], 600, 'Ornamento suave.')],
    ],
  ),

  // MELODIAS PARA PRACTICAR (dominio publico)
  Technique(
    id: 'melodias_infantiles',
    name: 'Melodías infantiles',
    glyph: 'armonia',
    color: _gold,
    objective: 'Aplicar afinación y respiración en melodías sencillas.',
    summary: 'Melodías tradicionales muy conocidas, ideales para empezar a cantar canciones completas.',
    how: ['Escuchá la melodía entera antes de cantar.', 'Respirá en las pausas, entre frases.', 'Las notas repetidas son notas más largas: no las cortes.'],
    levels: [
      [_E('Estrellita, ¿dónde estás?', _K.patronMelodico, [0, 0, 7, 7, 9, 9, 7, 5, 5, 4, 4, 2, 2, 0], 550, 'Do-Do-Sol-Sol-La-La-Sol: el salto de quinta, limpio.')],
      [_E('Martinillo', _K.patronMelodico, [0, 2, 4, 0, 0, 2, 4, 0, 4, 5, 7, 4, 5, 7], 500, 'Cada frase se repite: la segunda vez, más segura.')],
      [_E('María tenía un corderito', _K.patronMelodico, [4, 2, 0, 2, 4, 4, 4, 2, 2, 2, 4, 7, 7], 480, 'Las notas repetidas, parejas y afinadas.')],
    ],
  ),
  Technique(
    id: 'melodias_populares',
    name: 'Melodías populares',
    glyph: 'armonia',
    color: _gold,
    objective: 'Cantar melodías con saltos y ritmo.',
    summary: 'Melodías populares tradicionales con saltos más grandes y más ritmo.',
    how: ['Pensá la nota de llegada antes de cada salto.', 'Mantené el pulso parejo.', 'Respirá antes de cada frase.'],
    levels: [
      [_E('Cumpleaños feliz', _K.patronMelodico, [-5, -5, -3, -5, 0, -1, -5, -5, -3, -5, 2, 0], 550, 'El salto a la nota alta, sin empujar.')],
      [_E('Navidad, Navidad (Jingle Bells)', _K.patronMelodico, [4, 4, 4, 4, 4, 4, 4, 7, 0, 2, 4], 420, 'Notas repetidas con ritmo alegre.')],
      [_E('La cucaracha', _K.patronMelodico, [0, 0, 0, 5, 9, 0, 0, 0, 5, 9, 5, 5, 4, 4, 2, 2, 0], 380, 'Rápida y rítmica: dicción clara.')],
    ],
  ),
  Technique(
    id: 'melodias_clasicas',
    name: 'Melodías clásicas',
    glyph: 'armonia',
    color: _gold,
    objective: 'Legato, frases largas y saltos expresivos.',
    summary: 'Melodías clásicas y tradicionales de dominio público para trabajar el legato y el fraseo.',
    how: ['Todo ligado, sin cortar el aire dentro de la frase.', 'Frases largas: dosificá el aire.', 'Final de frase suave.'],
    levels: [
      [_E('Oda a la alegría (Beethoven)', _K.patronMelodico, [4, 4, 5, 7, 7, 5, 4, 2, 0, 0, 2, 4, 4, 2, 2], 520, 'Melodía por grados: legato y afinación fina.')],
      [_E('Noche de paz', _K.patronMelodico, [7, 9, 7, 4, 7, 9, 7, 4, 14, 14, 11, 12, 12, 7], 650, 'El salto a la nota aguda, liviano.')],
      [
        _E('Amazing Grace', _K.patronMelodico, [-5, 0, 4, 0, 4, 2, 0, -3, -5, -5, 0, 4, 0, 4, 2, 7], 520, 'Ligada y expresiva.'),
        _E('Greensleeves', _K.patronMelodico, [0, 3, 5, 7, 8, 7, 5, 2, -2, 0, 2, 3, 0, 0, -1, 0, 2, -1, -5], 450, 'En menor: cuidá el semitono 0 → -1.'),
      ],
    ],
  ),

  // 24. IMPROVISACION
  Technique(
    id: 'improvisacion',
    name: 'Improvisación vocal',
    glyph: 'ornamentos',
    color: _gold,
    objective: 'Llamada y respuesta, variación de motivos y pentatónica.',
    summary: 'Primero respondés imitando; después variás el motivo. En la parte libre, no hay respuestas incorrectas.',
    how: ['Imitá la llamada y cambiá solo una nota.', 'Usá la pentatónica como lugar seguro.'],
    notMeasured: 'La improvisación libre no se puntúa; los modelos para imitar sí.',
    levels: [
      [_E('Llamada y respuesta', _K.patronMelodico, [0, 2, 4, 2, 0, 4, 2, 0], 650, 'La segunda mitad es la respuesta.')],
      [_E('Variación de motivo', _K.patronMelodico, [0, 4, 7, 4, 0, 5, 9, 5, 0], 550, 'El mismo motivo, en otra altura.')],
      [_E('Pentatónica libre (modelo)', _K.patronMelodico, [0, 2, 4, 7, 9, 7, 4, 7, 4, 2, 0], 450, 'Usalo de base y después inventá.')],
    ],
  ),

  // 25. ARMONIZACION
  Technique(
    id: 'armonia_terceras',
    name: 'Armonía en terceras',
    glyph: 'armonia',
    color: _pink,
    objective: 'Cantar una tercera arriba de la melodía.',
    summary: 'Mientras cantás, el piano toca la melodía bajito y vos hacés la segunda voz una tercera arriba.',
    how: ['Usá auriculares: así el micrófono escucha solo tu voz.', 'Primero escuchá tu línea en "Cantá conmigo".'],
    notMeasured: 'Sin auriculares, el micrófono puede confundir tu voz con el piano.',
    levels: [
      [_E('Terceras en 3 notas', _K.patronMelodico, [4, 5, 7, 5, 4], 1000, 'Tu línea, arriba de la melodía.', accompany: [0, 2, 4, 2, 0])],
      [_E('Terceras en escala', _K.escalas, [4, 5, 7, 9, 11, 9, 7, 5, 4], 850, 'Paralelo a la melodía.', accompany: [0, 2, 4, 5, 7, 5, 4, 2, 0])],
      [_E('Terceras en frase', _K.patronMelodico, [7, 7, 9, 7, 5, 4, 4], 800, 'Afinado sobre la melodía.', accompany: [4, 4, 5, 4, 2, 0, 0])],
    ],
  ),
  Technique(
    id: 'armonia_sextas',
    name: 'Armonía en sextas',
    glyph: 'armonia',
    color: _pink,
    objective: 'Cantar una sexta abajo (o arriba) de la melodía.',
    summary: 'Una segunda voz más lejana y abierta: suena amplia y cálida.',
    how: ['Usá auriculares.', 'Pensá tu línea como una melodía propia.'],
    notMeasured: 'Sin auriculares, el micrófono puede confundir tu voz con el piano.',
    levels: [
      [_E('Sextas en 3 notas', _K.patronMelodico, [-5, -3, -1, -3, -5], 1000, 'Por debajo de la melodía.', accompany: [4, 5, 7, 5, 4])],
      [_E('Sextas en escala', _K.escalas, [-5, -3, -1, 0, 2, 0, -1, -3, -5], 850, 'Paralelas.', accompany: [4, 5, 7, 9, 11, 9, 7, 5, 4])],
      [_E('Sextas en frase', _K.patronMelodico, [-1, 0, 2, 0, -1, -3, -5], 800, 'Línea propia.', accompany: [7, 9, 11, 9, 7, 5, 4])],
    ],
  ),
  Technique(
    id: 'armonia_partes',
    name: 'Armonías de dos y tres partes',
    glyph: 'armonia',
    color: _pink,
    objective: 'Afinar sobre acordes y cantar voces intermedias.',
    summary: 'Cantás una voz del acorde mientras el piano toca otra: afinación sobre armonía.',
    how: ['Usá auriculares.', 'Escuchá el acorde y buscá tu nota dentro de él.'],
    notMeasured: 'Sin auriculares, el micrófono puede confundir tu voz con el piano.',
    levels: [
      [_E('Dos partes: voz de abajo', _K.patronMelodico, [0, 2, 0, -1, 0], 1100, 'El piano canta arriba.', accompany: [4, 5, 4, 2, 4])],
      [_E('Dos partes: voz de arriba', _K.patronMelodico, [7, 9, 7, 7, 7], 1100, 'El piano canta abajo.', accompany: [4, 5, 4, 2, 0])],
      [_E('Voz media de tres', _K.patronMelodico, [4, 5, 4, 2, 4], 1100, 'Sos la voz del medio.', accompany: [0, 2, 0, -1, 0])],
    ],
  ),

  // 27. MICROFONO
  Technique(
    id: 'microfono',
    name: 'Técnica de micrófono',
    glyph: 'microfono',
    color: _blue,
    objective: 'Distancia, explosivas y cambios según la intensidad.',
    summary: 'Cómo ubicar el micrófono, evitar saturar y manejar la "p" y la "b".',
    how: ['Un puño de distancia para cantar normal.', 'Fuerte: alejalo. Suave: acercalo.', 'Explosivas: girá apenas el micrófono.'],
    measures: [TechMeasure.dynamics],
    notMeasured: 'La app ve el volumen que llega, no la posición del micrófono.',
    levels: [
      [_E.guided('Posición y distancia', 'Practicá con tu micrófono o con el celular.', _micDrill)],
      [_E('Volumen parejo', _K.patronMelodico, [0, 2, 4, 5, 4, 2, 0], 800, 'Misma distancia, volumen parejo.')],
      [_E('Compensar con la distancia', _K.sostenerNota, [4], 5000, 'Crecé y alejate un poco a la vez.', dyn: DynShape.cresc)],
    ],
  ),
];
