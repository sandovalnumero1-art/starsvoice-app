/// Enciclopedia de tipos y subtipos de voz, con su tesitura aproximada
/// en notas MIDI (convencion C4 = Do central = 60, igual que
/// [midiToNoteName]). Los rangos son de repertorio, no limites
/// absolutos: alguien puede superarlos y seguir perteneciendo a otra
/// categoria -- por eso [closestVoiceSubtypes] devuelve varias
/// coincidencias ordenadas por afinidad, nunca una unica respuesta
/// tajante.
library;

enum VoiceFamily {
  masculinaAguda('Voces masculinas agudas'),
  tenor('Tenores'),
  baritono('Barítonos'),
  bajo('Bajos'),
  soprano('Sopranos'),
  mezzosoprano('Mezzosopranos'),
  contralto('Contraltos'),
  infantil('Voces infantiles y juveniles');

  const VoiceFamily(this.label);
  final String label;
}

class VoiceSubtype {
  const VoiceSubtype({
    required this.name,
    required this.family,
    required this.lowMidi,
    required this.highMidi,
    required this.traits,
    this.note,
  });

  final String name;
  final VoiceFamily family;

  /// Nota mas grave / aguda tipica de repertorio, en MIDI (C4 = 60).
  final int lowMidi;
  final int highMidi;

  /// 2 a 4 rasgos breves (no oraciones completas).
  final List<String> traits;

  /// Aclaracion opcional sobre extension excepcional ("algunos llegan a...").
  final String? note;
}

const voiceSubtypeCatalog = <VoiceSubtype>[
  // --- Voces masculinas agudas ---
  VoiceSubtype(
    name: 'Sopranista',
    family: VoiceFamily.masculinaAguda,
    lowMidi: 60,
    highMidi: 84,
    traits: ['Extremadamente aguda', 'Timbre brillante y liviano', 'Coordinación de cabeza muy desarrollada'],
    note: 'Algunos alcanzan Re6 o Mi6',
  ),
  VoiceSubtype(
    name: 'Contratenor soprano',
    family: VoiceFamily.masculinaAguda,
    lowMidi: 60,
    highMidi: 84,
    traits: ['Muy agudo', 'Claro y brillante', 'Puede confundirse con un sopranista'],
  ),
  VoiceSubtype(
    name: 'Contratenor mezzo',
    family: VoiceFamily.masculinaAguda,
    lowMidi: 57,
    highMidi: 81,
    traits: ['Más cuerpo que el soprano', 'Zona media desarrollada', 'Timbre cálido'],
    note: 'Algunos llegan a Do6',
  ),
  VoiceSubtype(
    name: 'Contratenor alto (altista)',
    family: VoiceFamily.masculinaAguda,
    lowMidi: 55,
    highMidi: 79,
    traits: ['Sonido más oscuro', 'Graves presentes', 'El más asociado históricamente al contratenor'],
    note: 'Algunos llegan a La5',
  ),

  // --- Tenores ---
  VoiceSubtype(
    name: 'Tenorino / tenor altino',
    family: VoiceFamily.tenor,
    lowMidi: 48,
    highMidi: 74,
    traits: ['Tenor excepcionalmente agudo', 'Voz pequeña o mediana', 'Graves relativamente débiles'],
    note: 'Algunos alcanzan Fa5',
  ),
  VoiceSubtype(
    name: 'Tenor ligero (leggiero)',
    family: VoiceFamily.tenor,
    lowMidi: 48,
    highMidi: 74,
    traits: ['Muy ágil', 'Poco peso', 'Excelente en escalas y ornamentos'],
  ),
  VoiceSubtype(
    name: 'Tenor de gracia',
    family: VoiceFamily.tenor,
    lowMidi: 48,
    highMidi: 74,
    traits: ['Muchísima flexibilidad', 'Sonido elegante', 'Clave en el bel canto'],
  ),
  VoiceSubtype(
    name: 'Tenor lírico-ligero',
    family: VoiceFamily.tenor,
    lowMidi: 48,
    highMidi: 72,
    traits: ['Entre ligero y lírico', 'Brillo con algo más de cuerpo', 'Zona media consistente'],
  ),
  VoiceSubtype(
    name: 'Tenor lírico',
    family: VoiceFamily.tenor,
    lowMidi: 48,
    highMidi: 72,
    traits: ['Timbre cálido y brillante', 'Zona media bien desarrollada', 'El tenor más común'],
  ),
  VoiceSubtype(
    name: 'Tenor lírico-spinto',
    family: VoiceFamily.tenor,
    lowMidi: 47,
    highMidi: 72,
    traits: ['Base lírica con más densidad', 'Mayor potencia', 'Agudos intensos'],
  ),
  VoiceSubtype(
    name: 'Tenor spinto',
    family: VoiceFamily.tenor,
    lowMidi: 47,
    highMidi: 72,
    traits: ['Voz potente', 'Más peso que el lírico', 'Zona central fuerte'],
  ),
  VoiceSubtype(
    name: 'Tenor dramático',
    family: VoiceFamily.tenor,
    lowMidi: 47,
    highMidi: 72,
    traits: ['Voz grande y oscura', 'Mucha potencia y resistencia', 'Agudos pesados'],
  ),
  VoiceSubtype(
    name: 'Heldentenor',
    family: VoiceFamily.tenor,
    lowMidi: 47,
    highMidi: 72,
    traits: ['Tenor "heroico" (Wagner)', 'Enorme resistencia y volumen', 'Timbre frecuentemente oscuro'],
  ),

  // --- Barítonos ---
  VoiceSubtype(
    name: 'Barítono Martin',
    family: VoiceFamily.baritono,
    lowMidi: 47,
    highMidi: 69,
    traits: ['El barítono más agudo', 'Muy ligero y brillante', 'Puede confundirse con tenor'],
    note: 'Algunos llegan a Do5',
  ),
  VoiceSubtype(
    name: 'Barítono ligero',
    family: VoiceFamily.baritono,
    lowMidi: 45,
    highMidi: 69,
    traits: ['Voz ágil y clara', 'Agudos relativamente fáciles', 'Menos peso'],
  ),
  VoiceSubtype(
    name: 'Barítono lírico',
    family: VoiceFamily.baritono,
    lowMidi: 43,
    highMidi: 67,
    traits: ['Cálido y redondo', 'Buenos medios', 'La categoría más habitual'],
  ),
  VoiceSubtype(
    name: 'Kavalierbariton',
    family: VoiceFamily.baritono,
    lowMidi: 43,
    highMidi: 69,
    traits: ['Más cuerpo que el lírico', 'Noble y potente', 'Repertorio alemán'],
  ),
  VoiceSubtype(
    name: 'Barítono lírico-spinto',
    family: VoiceFamily.baritono,
    lowMidi: 43,
    highMidi: 69,
    traits: ['Base lírica, más potencia', 'Mayor densidad', 'Centro robusto'],
  ),
  VoiceSubtype(
    name: 'Barítono Verdi',
    family: VoiceFamily.baritono,
    lowMidi: 43,
    highMidi: 69,
    traits: ['Centro muy poderoso', 'Agudos brillantes y fuertes', 'Repertorio italiano'],
  ),
  VoiceSubtype(
    name: 'Barítono dramático',
    family: VoiceFamily.baritono,
    lowMidi: 41,
    highMidi: 67,
    traits: ['Oscuro y grande', 'Mucho cuerpo', 'Graves sólidos'],
    note: 'Algunos llegan a La4',
  ),

  // --- Bajos ---
  VoiceSubtype(
    name: 'Bajo-barítono',
    family: VoiceFamily.bajo,
    lowMidi: 41,
    highMidi: 65,
    traits: ['Graves importantes', 'Zona media de barítono', 'Sonido oscuro y robusto'],
  ),
  VoiceSubtype(
    name: 'Bajo cantante',
    family: VoiceFamily.bajo,
    lowMidi: 40,
    highMidi: 65,
    traits: ['Graves fuertes', 'Zona media expresiva', 'Más flexible que un bajo profundo'],
  ),
  VoiceSubtype(
    name: 'Bajo lírico',
    family: VoiceFamily.bajo,
    lowMidi: 40,
    highMidi: 64,
    traits: ['Oscuro pero suave', 'Buena flexibilidad', 'Menos pesado que el dramático'],
  ),
  VoiceSubtype(
    name: 'Bajo buffo',
    family: VoiceFamily.bajo,
    lowMidi: 40,
    highMidi: 64,
    traits: ['Articulación y agilidad', 'Personajes cómicos', 'Fuerte capacidad actoral'],
  ),
  VoiceSubtype(
    name: 'Bajo dramático',
    family: VoiceFamily.bajo,
    lowMidi: 38,
    highMidi: 64,
    traits: ['Muy potente', 'Oscuro, gran volumen', 'Mucha densidad'],
  ),
  VoiceSubtype(
    name: 'Bajo profundo (basso profondo)',
    family: VoiceFamily.bajo,
    lowMidi: 36,
    highMidi: 62,
    traits: ['Una de las voces más graves', 'Sonido extremadamente oscuro', 'Mucho peso vocal'],
    note: 'Algunos llegan a Si1 o más grave',
  ),
  VoiceSubtype(
    name: 'Bajo profundo ruso (oktavist)',
    family: VoiceFamily.bajo,
    lowMidi: 36,
    highMidi: 60,
    traits: ['Especialización coral ortodoxa', 'Extremadamente grave', 'Categoría poco común'],
    note: 'Algunos llegan a Sol1 o Fa1',
  ),

  // --- Sopranos ---
  VoiceSubtype(
    name: 'Soprano soubrette',
    family: VoiceFamily.soprano,
    lowMidi: 60,
    highMidi: 86,
    traits: ['Ligera y juvenil', 'Brillante y ágil', 'Poco peso vocal'],
  ),
  VoiceSubtype(
    name: 'Soprano ligera',
    family: VoiceFamily.soprano,
    lowMidi: 60,
    highMidi: 88,
    traits: ['Muy brillante', 'Fácil acceso al agudo', 'Gran flexibilidad'],
  ),
  VoiceSubtype(
    name: 'Soprano lírica de coloratura',
    family: VoiceFamily.soprano,
    lowMidi: 60,
    highMidi: 89,
    traits: ['Muy ágil, sobreagudos', 'Trinos y escalas rápidas', 'Sonido brillante y liviano'],
  ),
  VoiceSubtype(
    name: 'Soprano dramática de coloratura',
    family: VoiceFamily.soprano,
    lowMidi: 59,
    highMidi: 89,
    traits: ['Agilidad de coloratura', 'Mucho más peso', 'Agudos poderosos'],
  ),
  VoiceSubtype(
    name: 'Soprano lírica',
    family: VoiceFamily.soprano,
    lowMidi: 60,
    highMidi: 84,
    traits: ['Cálida y redonda', 'Zona media equilibrada', 'Menos pesada que la spinto'],
  ),
  VoiceSubtype(
    name: 'Soprano lírico-spinto',
    family: VoiceFamily.soprano,
    lowMidi: 59,
    highMidi: 84,
    traits: ['Sonido lírico, más volumen', 'Mayor densidad', 'Agudos potentes'],
  ),
  VoiceSubtype(
    name: 'Soprano spinto',
    family: VoiceFamily.soprano,
    lowMidi: 59,
    highMidi: 84,
    traits: ['Poderosa', 'Atraviesa una orquesta grande', 'Agudos intensos'],
  ),
  VoiceSubtype(
    name: 'Soprano dramática',
    family: VoiceFamily.soprano,
    lowMidi: 57,
    highMidi: 84,
    traits: ['Voz grande, oscura para soprano', 'Potente, mucha resistencia', 'Centro y graves desarrollados'],
  ),
  VoiceSubtype(
    name: 'Soprano wagneriana',
    family: VoiceFamily.soprano,
    lowMidi: 57,
    highMidi: 84,
    traits: ['Potencia y resistencia', 'Gran densidad', 'Proyecta sobre orquestas enormes'],
  ),

  // --- Mezzosopranos ---
  VoiceSubtype(
    name: 'Mezzosoprano de coloratura',
    family: VoiceFamily.mezzosoprano,
    lowMidi: 55,
    highMidi: 83,
    traits: ['Mucha agilidad', 'Graves sólidos', 'Ornamentaciones rápidas'],
  ),
  VoiceSubtype(
    name: 'Mezzosoprano ligera',
    family: VoiceFamily.mezzosoprano,
    lowMidi: 55,
    highMidi: 83,
    traits: ['Sonido claro', 'Flexible', 'Agudos fáciles'],
  ),
  VoiceSubtype(
    name: 'Mezzosoprano lírica',
    family: VoiceFamily.mezzosoprano,
    lowMidi: 55,
    highMidi: 81,
    traits: ['Cálida y redonda', 'Centro fuerte', 'Graves presentes'],
  ),
  VoiceSubtype(
    name: 'Mezzosoprano dramática',
    family: VoiceFamily.mezzosoprano,
    lowMidi: 53,
    highMidi: 81,
    traits: ['Oscura y potente', 'Graves fuertes', 'Zona media muy desarrollada'],
  ),

  // --- Contraltos ---
  VoiceSubtype(
    name: 'Contralto de coloratura',
    family: VoiceFamily.contralto,
    lowMidi: 52,
    highMidi: 79,
    traits: ['Grave y ágil', 'Flexible', 'Capacidad de ornamentar'],
  ),
  VoiceSubtype(
    name: 'Contralto lírica',
    family: VoiceFamily.contralto,
    lowMidi: 52,
    highMidi: 77,
    traits: ['Profunda y cálida', 'Oscura', 'Menos pesada que la dramática'],
  ),
  VoiceSubtype(
    name: 'Contralto dramática',
    family: VoiceFamily.contralto,
    lowMidi: 50,
    highMidi: 77,
    traits: ['Una de las voces femeninas más graves', 'Muy potente', 'Mucha densidad vocal'],
    note: 'Algunas bajan hasta Do3',
  ),

  // --- Voces infantiles y juveniles ---
  VoiceSubtype(
    name: 'Tiple / treble',
    family: VoiceFamily.infantil,
    lowMidi: 60,
    highMidi: 84,
    traits: ['Voz infantil aguda', 'Antes de la muda vocal', 'Voces blancas'],
  ),
  VoiceSubtype(
    name: 'Niño soprano',
    family: VoiceFamily.infantil,
    lowMidi: 60,
    highMidi: 84,
    traits: ['Voz infantil aguda entrenada'],
    note: 'Algunos superan Do6',
  ),
  VoiceSubtype(
    name: 'Niño alto',
    family: VoiceFamily.infantil,
    lowMidi: 55,
    highMidi: 79,
    traits: ['Voz infantil más grave'],
  ),
  VoiceSubtype(
    name: 'Voz cambiata',
    family: VoiceFamily.infantil,
    lowMidi: 45,
    highMidi: 65,
    traits: ['Adolescente en muda vocal', 'El rango cambia rápidamente', 'No conviene clasificar rígido todavía'],
  ),
];

/// Registros de tecnica -- NO son tipos de voz (cualquier tipo puede
/// usarlos), asi que no participan del matching por rango.
const voiceRegisters = <(String name, String description)>[
  ('Voz de pecho', 'Registro modal, mayor sensación de cuerpo.'),
  ('Voz mixta', 'Coordinación que conecta la zona grave con la aguda.'),
  ('Voz de cabeza', 'Producción superior con resonancia y coordinación propias.'),
  ('Falsete', 'Registro superior, especialmente reconocible en voces masculinas.'),
  ('Flageolet', 'Registro muy agudo utilizado por algunos cantantes.'),
  ('Registro de silbido', 'Extremadamente agudo, desde aprox. Do6 hacia arriba; algunas voces llegan a Do7 o más.'),
];

/// Devuelve los [max] subtipos cuyo rango se superpone o esta mas cerca
/// del [lowMidi]-[highMidi] medido, ordenados por afinidad (mejor
/// primero). Pensado para sugerir, nunca para afirmar con certeza.
List<VoiceSubtype> closestVoiceSubtypes({
  required int lowMidi,
  required int highMidi,
  int max = 3,
}) {
  final scored = voiceSubtypeCatalog.map((s) {
    final overlapLow = lowMidi > s.lowMidi ? lowMidi : s.lowMidi;
    final overlapHigh = highMidi < s.highMidi ? highMidi : s.highMidi;
    final overlap = (overlapHigh - overlapLow).clamp(0, 1 << 30);
    final measuredCenter = (lowMidi + highMidi) / 2;
    final subtypeCenter = (s.lowMidi + s.highMidi) / 2;
    final centerDistance = (measuredCenter - subtypeCenter).abs();
    // Prioriza superposicion real; el centro solo desempata.
    final score = overlap * 10 - centerDistance;
    return (subtype: s, score: score);
  }).toList()
    ..sort((a, b) => b.score.compareTo(a.score));
  return [for (final s in scored.take(max)) s.subtype];
}
