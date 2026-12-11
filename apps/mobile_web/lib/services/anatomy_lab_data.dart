import 'dart:math' as math;
import 'dart:ui';

import 'academy_catalog.dart';
import 'anatomy_3d.dart';
import 'voice_synth.dart';

/// Estructura que se explora en el laboratorio.
enum LabFocus {
  all('Cuerpo', 'Lo que ocurre al cantar', 'Vista interactiva',
      'Seleccioná una estructura para ampliar su anatomía. Las áreas iluminadas te ayudan a relacionar respiración, fonación y articulación.',
      ['tract', 'folds'], ['Tracto vocal · vista lateral', 'Pliegues vocales · detalle']),
  pulmones('Pulmones', 'Pulmones y respiración', 'Respiración',
      'El aire entra y sale de los pulmones. La expansión del tórax y los movimientos del diafragma acompañan el ciclo respiratorio.',
      ['support', 'tract'], ['Pulmones y sistemas de apoyo', 'Tracto vocal y vía aérea']),
  diafragma('Diafragma', 'Diafragma', 'Soporte respiratorio',
      'Durante la inhalación, el diafragma se contrae y desciende; al exhalar se relaja y asciende. La coordinación es importante para el canto.',
      ['support', 'tract'], ['Diafragma y musculatura', 'Recorrido hacia la laringe']),
  laringe('Laringe', 'Laringe y fonación', 'Producción de voz',
      'Los pliegues vocales vibran durante la fonación. Su comportamiento cambia con la altura y las condiciones de la emisión.',
      ['larynx', 'folds'], ['Laringe · detalle', 'Pliegues vocales · vista superior']),
  boca('Boca y lengua', 'Boca y lengua', 'Articulación',
      'La lengua, los labios, la mandíbula y el paladar contribuyen a formar vocales y modificar el timbre.',
      ['tract', 'vocal-front'], ['Corte lateral de la cavidad oral', 'Tracto vocal · vista frontal']),
  folds('Pliegues vocales', 'Pliegues vocales', 'Fonación',
      'Durante la respiración se separan; para la fonación se aproximan y vibran. La visualización es un esquema simplificado.',
      ['folds', 'larynx'], ['Glotis · vista superior', 'Laringe · detalle']);

  const LabFocus(this.chip, this.title, this.tag, this.desc, this.images, this.labels);
  final String chip;
  final String title;
  final String tag;
  final String desc;
  final List<String> images;
  final List<String> labels;

  /// Ilustracion ampliada que reemplaza al cuerpo (null: se ve el cuerpo).
  String? get detail => switch (this) {
    LabFocus.boca => 'tract',
    LabFocus.laringe => 'larynx',
    LabFocus.folds => 'folds',
    _ => null,
  };

  /// Estructuras del futuro modelo GLB que corresponden.
  List<AnatomyPart> get parts => switch (this) {
    LabFocus.all => const [],
    LabFocus.pulmones => const [AnatomyPart.lungs, AnatomyPart.ribcage, AnatomyPart.trachea],
    LabFocus.diafragma => const [AnatomyPart.diaphragm],
    LabFocus.laringe => const [AnatomyPart.larynx, AnatomyPart.pharynx],
    LabFocus.boca => const [AnatomyPart.tongue, AnatomyPart.jaw, AnatomyPart.lips, AnatomyPart.oralCavity, AnatomyPart.hardPalate, AnatomyPart.softPalate, AnatomyPart.nasalCavity],
    LabFocus.folds => const [AnatomyPart.vocalFolds, AnatomyPart.glottis],
  };
}

enum LabView { front, side, back, spin }

/// Una de las 10 tecnicas animadas del laboratorio.
class LabTech {
  const LabTech(this.key, this.title, this.desc, this.focus, this.seconds, this.academyId);
  final String key;
  final String title;
  final String desc;

  /// Donde se ilumina: pulmones, boca o laringe.
  final LabFocus focus;
  final double seconds;

  /// Tecnica de la academia para practicar.
  final String academyId;

  String get zone => switch (focus) {
    LabFocus.pulmones => 'respiración',
    LabFocus.boca => 'articulación',
    _ => 'laringe',
  };

  /// Movimiento ilustrativo (0-1) en la fraccion p del ciclo.
  double motion(double p) => switch (key) {
    'resp' => (math.sin(p * 2 * math.pi) + 1) / 2,
    'gliss' || 'mixta' => p,
    'melisma' => const [0.0, 0.5, 1.0, 0.5, 0.0][math.min(4, (p * 5).floor())],
    'vibrato' => 0.5 + 0.5 * math.sin(p * 2 * math.pi * 22),
    'vocales' => ((p * 5).floor() % 5) / 4,
    'staccato' => (p * 6) % 1 < 0.45 ? 1 : 0,
    'belting' => math.sin(p * math.pi),
    _ => 0.5 + 0.5 * math.sin(p * math.pi * 2),
  };

  /// Apertura de la glotis en el esquema (0 cerrada - 1 abierta).
  double glottis(double t) {
    final p = (t / seconds) % 1;
    return switch (key) {
      'resp' => 1,
      'staccato' => (p * 6) % 1 < 0.45 ? 0.08 : 0.85,
      'gliss' => 0.12,
      _ => 0.06 + 0.06 * (math.sin(t * 19).abs()),
    };
  }

  /// Curva de la trayectoria (altura relativa 0-1) para dibujar.
  double wave(double p) => switch (key) {
    'gliss' => _ease(p),
    'resp' => (math.sin(p * 4 * math.pi - math.pi / 2) + 1) / 2,
    'melisma' => const [0.0, 0.35, 0.8, 0.35, 0.0, 0.3][math.min(5, (p * 6).floor())],
    'vibrato' => 0.5 + 0.35 * math.sin(p * 2 * math.pi * 10),
    'vocales' => 0.5,
    'legato' => 0.25 + 0.5 * (0.5 + 0.5 * math.sin(p * 3 * math.pi - math.pi / 2)) * p.clamp(0.3, 1.0),
    'staccato' => (p * 6) % 1 < 0.3 ? 0.85 : 0.1,
    'mixta' => 0.15 + 0.75 * _ease(p),
    'belting' => 0.1 + 0.7 * math.sin(p * math.pi * 0.7),
    _ => 0.5 + 0.4 * math.sin(p * 2 * math.pi * 4),
  };

  /// Sonido de referencia sintetizado (no es una voz humana).
  SynthDemo demo(double speed) {
    final dur = seconds / speed;
    double p(double t) => (t / dur).clamp(0.0, 1.0);
    return SynthDemo(title, dur, (t) {
      final x = p(t);
      return switch (key) {
        'gliss' => 57 + 12 * x,
        'vibrato' => 57 + 0.19 * math.sin(t * speed * 2 * math.pi * 5.5),
        'melisma' => 60.0 + const [0, 2, 4, 2, 0][math.min(4, (x * 5).floor())],
        'legato' => 60.0 + const [0, 2, 4][math.min(2, (x * 3).floor())],
        'mixta' => 55 + 9 * x,
        'belting' => 61 + 4 * x,
        _ => 57,
      };
    }, ampAt: key == 'staccato' ? (t) => (p(t) * 6) % 1 < 0.45 ? 0.8 : 0.0 : null);
  }
}

double _ease(double x) => (1 - math.cos(math.pi * x.clamp(0.0, 1.0))) / 2;

const labTechs = <LabTech>[
  LabTech('gliss', 'Glissando', 'La altura cambia de manera continua. Se ilustran coordinación laríngea y desplazamiento tonal.', LabFocus.laringe, 6, 'glissando'),
  LabTech('resp', 'Respiración', 'Inhalación y exhalación coordinadas. La caja torácica y el diafragma participan en la ventilación.', LabFocus.pulmones, 8, 'resp_costo'),
  LabTech('melisma', 'Melismas', 'Varias notas cantadas sobre una sola vocal. Practicá precisión y agilidad sin tensión.', LabFocus.boca, 6, 'melisma'),
  LabTech('vibrato', 'Vibrato', 'Oscilación periódica de altura en una emisión sostenida; el movimiento es ilustrativo.', LabFocus.laringe, 6, 'vibrato'),
  LabTech('vocales', 'Vocales', 'Observá cómo la lengua, la mandíbula y los labios modifican el tracto vocal.', LabFocus.boca, 6, 'trans_vocalicas'),
  LabTech('legato', 'Legato', 'Enlazá notas de forma continua manteniendo una emisión cómoda.', LabFocus.laringe, 6, 'legato_puro'),
  LabTech('staccato', 'Staccato', 'Notas breves y separadas; evitá golpes bruscos de la voz.', LabFocus.laringe, 6, 'staccato'),
  LabTech('mixta', 'Voz mixta', 'Explorá transiciones de registro con distintas intensidades y vocales.', LabFocus.laringe, 6, 'mixta'),
  LabTech('belting', 'Belting', 'Representación educativa de coordinación de voz intensa. Practicá solo con comodidad y guía adecuada.', LabFocus.laringe, 6, 'belting'),
  LabTech('twang', 'Twang', 'Exploración tímbrica de configuraciones del tracto vocal, sin confundir twang con nasalidad.', LabFocus.boca, 6, 'twang'),
];

LabTech labTechByKey(String key) => labTechs.firstWhere((t) => t.key == key, orElse: () => labTechs.first);

/// Visualizacion del laboratorio para cada tecnica de la academia.
LabTech labTechFor(String academyId) {
  for (final t in labTechs) {
    if (t.academyId == academyId) return t;
  }
  const direct = <String, String>{
    'staccato': 'staccato',
    'twang': 'twang',
    'raspada': 'twang',
    'distorsion': 'twang',
    'mixta': 'mixta',
    'cabeza': 'mixta',
    'falsete': 'mixta',
    'pecho': 'belting',
    'transiciones': 'mixta',
    'pasaje': 'mixta',
    'saltos_octava': 'mixta',
    'uniformidad': 'mixta',
    'intensidades': 'belting',
    'rock': 'belting',
    'microfono': 'belting',
    'portamento': 'gliss',
    'sirenas': 'gliss',
    'afin_ascendente': 'gliss',
    'afin_descendente': 'gliss',
    'articulacion_expresiva': 'staccato',
  };
  if (direct[academyId] case final k?) return labTechByKey(k);
  final cat = categoryOfTechnique(academyId)?.id;
  return labTechByKey(switch (cat) {
    'respiracion' || 'dinamicas' => 'resp',
    'calentamiento' || 'resonancia' || 'articulacion' || 'diccion' => 'vocales',
    'melismas' || 'riffs' || 'agilidad' || 'improvisacion' => 'melisma',
    'vibrato' => 'vibrato',
    'glissandos' => 'gliss',
    'legato' || 'interpretacion' || 'armonizacion' => 'legato',
    'registros' || 'pecho' || 'cabeza' || 'falsete' || 'mixta' => 'mixta',
    'belting' || 'efectos' => 'belting',
    'twang' => 'twang',
    _ => 'legato',
  });
}

/// Punto iluminado sobre la ilustracion (fracciones del ancho y alto de la
/// imagen) y su tamano relativo al ancho.
class LabHotspot {
  const LabHotspot(this.center, this.w, this.h);
  final Offset center;
  final double w;
  final double h;
}

/// Ubicacion de cada estructura en las 4 ilustraciones de cuerpo.
LabHotspot? labHotspot(bool female, LabView view, LabFocus focus) {
  final side = view == LabView.side;
  const table = <String, List<LabHotspot>>{
    // [laringe, pulmones, diafragma, boca]
    'm-front': [LabHotspot(Offset(0.563, 0.161), 0.16, 0.05), LabHotspot(Offset(0.563, 0.275), 0.42, 0.13), LabHotspot(Offset(0.563, 0.338), 0.40, 0.035), LabHotspot(Offset(0.563, 0.117), 0.14, 0.04)],
    'f-front': [LabHotspot(Offset(0.53, 0.18), 0.19, 0.05), LabHotspot(Offset(0.53, 0.285), 0.48, 0.13), LabHotspot(Offset(0.53, 0.348), 0.42, 0.035), LabHotspot(Offset(0.524, 0.142), 0.16, 0.04)],
    'm-side': [LabHotspot(Offset(0.46, 0.146), 0.17, 0.05), LabHotspot(Offset(0.52, 0.265), 0.34, 0.13), LabHotspot(Offset(0.53, 0.338), 0.30, 0.035), LabHotspot(Offset(0.574, 0.107), 0.15, 0.04)],
    'f-side': [LabHotspot(Offset(0.414, 0.171), 0.17, 0.05), LabHotspot(Offset(0.5, 0.283), 0.34, 0.12), LabHotspot(Offset(0.5, 0.352), 0.30, 0.035), LabHotspot(Offset(0.54, 0.137), 0.15, 0.04)],
  };
  final list = table['${female ? 'f' : 'm'}-${side ? 'side' : 'front'}']!;
  return switch (focus) {
    LabFocus.laringe || LabFocus.folds => list[0],
    LabFocus.pulmones => list[1],
    LabFocus.diafragma => list[2],
    LabFocus.boca => list[3],
    LabFocus.all => null,
  };
}
