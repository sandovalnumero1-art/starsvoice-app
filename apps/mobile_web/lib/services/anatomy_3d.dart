import 'package:flutter/widgets.dart';

// Preparacion para el laboratorio anatomico 3D (modelos de hombre y mujer).
//
// Todavia NO hay modelos ni animaciones: esta capa define como se conectan
// cuando existan, sin tocar las pantallas de la academia.
//
// Como integrarlos:
//  1. Exportar cada modelo como GLB/glTF 2.0 en
//     apps/mobile_web/assets/anatomy/male.glb y female.glb (ver [Anatomy3D.modelAsset]).
//  2. Nombrar cada nodo/malla con el id de [AnatomyPart] (p. ej. "vocal_folds",
//     "diaphragm") para poder resaltarlos, volverlos transparentes y seleccionarlos.
//  3. Nombrar cada clip de animacion con el id de [Anim3DSpec] (p. ej.
//     "breathing_diaphragm", "vowel_a"). Duracion de referencia en [Anim3DSpec.durationMs].
//  4. Implementar [AnatomyRenderer] con el motor elegido (un visor glTF) y
//     asignarlo en main: `Anatomy3D.renderer = MiVisor();`.
//     Nota: un motor con codigo nativo nuevo requiere publicar una version en
//     Play (no llega por parche OTA de Shorebird).
//  5. Listo: cada tecnica y cada ejercicio ya saben que animacion, camara y
//     estructuras mostrar ([Anim3DRegistry.forExercise]).

enum AnatomyModel { male, female }

/// Estructuras anatomicas que el modelo debe exponer (nombre del nodo = id).
enum AnatomyPart {
  lungs('lungs', 'Pulmones'),
  diaphragm('diaphragm', 'Diafragma'),
  ribcage('ribcage', 'Caja torácica'),
  trachea('trachea', 'Tráquea'),
  larynx('larynx', 'Laringe'),
  vocalFolds('vocal_folds', 'Pliegues vocales'),
  glottis('glottis', 'Glotis'),
  pharynx('pharynx', 'Faringe'),
  oralCavity('oral_cavity', 'Cavidad oral'),
  nasalCavity('nasal_cavity', 'Cavidad nasal'),
  tongue('tongue', 'Lengua'),
  jaw('jaw', 'Mandíbula'),
  lips('lips', 'Labios'),
  hardPalate('hard_palate', 'Paladar duro'),
  softPalate('soft_palate', 'Paladar blando');

  const AnatomyPart(this.id, this.label);
  final String id;
  final String label;
}

enum CameraAngle {
  front('Frontal'),
  side('Lateral'),
  back('Posterior'),
  orbit('360°'),
  larynxClose('Laringe (cerca)'),
  mouthClose('Boca (cerca)'),
  torso('Torso');

  const CameraAngle(this.label);
  final String label;
}

/// Momento de la animacion (fraccion 0-1) en el que pasa algo: sirve para
/// sincronizar texto, audio o resaltar una estructura.
class SyncEvent {
  const SyncEvent(this.at, this.label, {this.highlight = const []});
  final double at;
  final String label;
  final List<AnatomyPart> highlight;
}

/// Una animacion educativa. Su [id] es el nombre del clip en el GLB.
class Anim3DSpec {
  const Anim3DSpec({
    required this.id,
    required this.title,
    required this.parts,
    required this.camera,
    required this.explanation,
    this.durationMs = 6000,
    this.loop = true,
    this.events = const [],
  });
  final String id;
  final String title;
  final List<AnatomyPart> parts;
  final CameraAngle camera;
  final String explanation;
  final int durationMs;
  final bool loop;
  final List<SyncEvent> events;
}

typedef _A = AnatomyPart;
typedef _C = CameraAngle;

class Anim3DRegistry {
  /// Todas las animaciones previstas (ampliable: agregar aca y en el GLB).
  static const specs = <Anim3DSpec>[
    Anim3DSpec(
      id: 'breathing_diaphragm',
      title: 'Diafragma en la respiración',
      parts: [_A.diaphragm, _A.lungs, _A.ribcage],
      camera: _C.torso,
      explanation: 'Al inspirar, el diafragma desciende y los pulmones se llenan; al exhalar, vuelve a subir de a poco.',
      events: [SyncEvent(0, 'Inspiración', highlight: [_A.diaphragm]), SyncEvent(0.45, 'Exhalación', highlight: [_A.lungs])],
    ),
    Anim3DSpec(id: 'ribcage_expansion', title: 'Expansión costal', parts: [_A.ribcage, _A.lungs], camera: _C.front, explanation: 'Las costillas se abren hacia los costados al inspirar.'),
    Anim3DSpec(id: 'airflow_control', title: 'Recorrido del aire', parts: [_A.lungs, _A.trachea, _A.larynx, _A.oralCavity], camera: _C.side, explanation: 'El aire sale de los pulmones, sube por la tráquea y atraviesa la laringe.'),
    Anim3DSpec(id: 'breathing_phrase', title: 'Respirar entre frases', parts: [_A.diaphragm, _A.lungs], camera: _C.torso, explanation: 'Una respiración rápida y silenciosa antes de cada frase.'),
    Anim3DSpec(id: 'posture_alignment', title: 'Alineación corporal', parts: [_A.ribcage, _A.larynx], camera: _C.orbit, explanation: 'Cabeza, cuello y torso alineados sin rigidez.'),
    Anim3DSpec(
      id: 'vocal_folds_phonation',
      title: 'Pliegues vocales en la fonación',
      parts: [_A.vocalFolds, _A.glottis, _A.larynx],
      camera: _C.larynxClose,
      explanation: 'Los pliegues vocales se acercan y vibran con el paso del aire; la glotis se abre y se cierra.',
      events: [SyncEvent(0, 'Glotis abierta (respiración)'), SyncEvent(0.3, 'Aducción: se acercan'), SyncEvent(0.5, 'Vibración')],
    ),
    Anim3DSpec(id: 'vocal_folds_pitch', title: 'Altura: estiramiento de los pliegues', parts: [_A.vocalFolds, _A.larynx], camera: _C.larynxClose, explanation: 'Para subir, los pliegues se alargan y se afinan; para bajar, se acortan y engrosan.'),
    Anim3DSpec(id: 'lip_trill', title: 'Trino de labios', parts: [_A.lips, _A.vocalFolds], camera: _C.mouthClose, explanation: 'Los labios vibran con el aire y equilibran la presión sobre los pliegues.'),
    Anim3DSpec(id: 'tongue_trill', title: 'Trino de lengua', parts: [_A.tongue, _A.hardPalate], camera: _C.side, explanation: 'La punta de la lengua vibra contra los alvéolos.'),
    Anim3DSpec(id: 'humming_resonance', title: 'Humming', parts: [_A.lips, _A.nasalCavity, _A.softPalate], camera: _C.side, explanation: 'Con la boca cerrada, el sonido resuena en la cavidad nasal.'),
    Anim3DSpec(id: 'semi_occluded_straw', title: 'Fonación semiocluida', parts: [_A.lips, _A.oralCavity, _A.vocalFolds], camera: _C.side, explanation: 'La salida estrecha del aire equilibra la presión y reduce el esfuerzo.'),
    Anim3DSpec(id: 'mouth_opening', title: 'Apertura de la boca', parts: [_A.jaw, _A.oralCavity], camera: _C.side, explanation: 'La mandíbula baja de forma natural, sin empujar.'),
    Anim3DSpec(id: 'tongue_articulation', title: 'Articulación de la lengua', parts: [_A.tongue, _A.hardPalate, _A.softPalate], camera: _C.side, explanation: 'La lengua cambia de forma para cada consonante y vocal.'),
    Anim3DSpec(id: 'lip_rounding', title: 'Redondeo labial', parts: [_A.lips], camera: _C.mouthClose, explanation: 'Los labios se redondean (o, u) o se estiran (e, i).'),
    Anim3DSpec(id: 'diction_consonants', title: 'Consonantes', parts: [_A.lips, _A.tongue, _A.hardPalate], camera: _C.side, explanation: 'Dónde se forma cada consonante.'),
    Anim3DSpec(id: 'vowel_a', title: 'Vocal A', parts: [_A.jaw, _A.tongue, _A.oralCavity], camera: _C.side, explanation: 'Mandíbula abierta, lengua baja y ancha.'),
    Anim3DSpec(id: 'vowel_e', title: 'Vocal E', parts: [_A.tongue, _A.oralCavity], camera: _C.side, explanation: 'Lengua media y adelantada.'),
    Anim3DSpec(id: 'vowel_i', title: 'Vocal I', parts: [_A.tongue, _A.hardPalate], camera: _C.side, explanation: 'Lengua alta y adelante, cerca del paladar.'),
    Anim3DSpec(id: 'vowel_o', title: 'Vocal O', parts: [_A.lips, _A.tongue], camera: _C.side, explanation: 'Labios redondeados, lengua media y atrás.'),
    Anim3DSpec(id: 'vowel_u', title: 'Vocal U', parts: [_A.lips, _A.tongue], camera: _C.side, explanation: 'Labios adelante y redondos, lengua alta y atrás.'),
    Anim3DSpec(id: 'vowel_transitions', title: 'Transiciones vocálicas', parts: [_A.tongue, _A.lips, _A.jaw], camera: _C.side, explanation: 'Cambios de forma de la boca sin cortar el sonido.'),
    Anim3DSpec(id: 'vowel_modification', title: 'Modificación vocálica', parts: [_A.oralCavity, _A.pharynx, _A.jaw], camera: _C.side, explanation: 'Al subir, el espacio de la boca y la faringe se ajusta.'),
    Anim3DSpec(id: 'resonance_tract', title: 'Tracto vocal y resonancia', parts: [_A.pharynx, _A.oralCavity, _A.nasalCavity, _A.softPalate], camera: _C.side, explanation: 'La forma del tracto vocal colorea el sonido.'),
    Anim3DSpec(id: 'melisma_three_notes', title: 'Melisma de 3 notas', parts: [_A.vocalFolds, _A.larynx], camera: _C.larynxClose, explanation: 'Cambios rápidos y pequeños de altura sobre una vocal.'),
    Anim3DSpec(id: 'melisma_five_notes', title: 'Melisma de 5 notas', parts: [_A.vocalFolds, _A.larynx], camera: _C.larynxClose, explanation: 'Cinco cambios de altura ligados.'),
    Anim3DSpec(id: 'melisma_advanced', title: 'Melisma avanzado', parts: [_A.vocalFolds, _A.larynx], camera: _C.larynxClose, explanation: 'Secuencias rápidas con saltos y giros.'),
    Anim3DSpec(id: 'ornament_turn', title: 'Ornamentos', parts: [_A.vocalFolds], camera: _C.larynxClose, explanation: 'Adornos breves alrededor de una nota.'),
    Anim3DSpec(id: 'runs_agility', title: 'Runs y agilidad', parts: [_A.vocalFolds, _A.larynx], camera: _C.larynxClose, explanation: 'Cambios rápidos de altura con la voz liviana.'),
    Anim3DSpec(id: 'vibrato_demonstration', title: 'Vibrato', parts: [_A.vocalFolds, _A.larynx], camera: _C.larynxClose, explanation: 'Una oscilación regular de la altura, de unas 5 a 7 veces por segundo, cuando la voz está libre.'),
    Anim3DSpec(id: 'glissando', title: 'Glissando', parts: [_A.vocalFolds], camera: _C.larynxClose, explanation: 'Los pliegues se estiran o acortan de forma continua.'),
    Anim3DSpec(id: 'portamento', title: 'Portamento', parts: [_A.vocalFolds], camera: _C.larynxClose, explanation: 'Un deslizamiento breve hacia la nota siguiente.'),
    Anim3DSpec(id: 'legato', title: 'Legato', parts: [_A.vocalFolds, _A.glottis], camera: _C.larynxClose, explanation: 'La vibración no se interrumpe entre notas.'),
    Anim3DSpec(id: 'staccato', title: 'Staccato', parts: [_A.vocalFolds, _A.glottis, _A.diaphragm], camera: _C.larynxClose, explanation: 'Inicios y finales cortos y limpios de la vibración.'),
    Anim3DSpec(id: 'chest_voice', title: 'Voz de pecho', parts: [_A.vocalFolds, _A.larynx], camera: _C.larynxClose, explanation: 'Pliegues más gruesos y con más contacto.'),
    Anim3DSpec(id: 'head_voice', title: 'Voz de cabeza', parts: [_A.vocalFolds, _A.larynx], camera: _C.larynxClose, explanation: 'Pliegues más finos y estirados.'),
    Anim3DSpec(id: 'falsetto', title: 'Falsete', parts: [_A.vocalFolds, _A.glottis], camera: _C.larynxClose, explanation: 'Vibran solo los bordes, con poco contacto.'),
    Anim3DSpec(id: 'mixed_voice', title: 'Voz mixta', parts: [_A.vocalFolds, _A.larynx, _A.pharynx], camera: _C.larynxClose, explanation: 'Una coordinación intermedia entre pecho y cabeza.'),
    Anim3DSpec(id: 'register_transition', title: 'Transición entre registros', parts: [_A.vocalFolds, _A.larynx], camera: _C.larynxClose, explanation: 'El cambio progresivo de la forma de vibración.'),
    Anim3DSpec(id: 'belting', title: 'Belting', parts: [_A.larynx, _A.pharynx, _A.oralCavity], camera: _C.side, explanation: 'Una emisión intensa y brillante en la zona media-aguda.'),
    Anim3DSpec(id: 'twang', title: 'Twang', parts: [_A.pharynx, _A.larynx], camera: _C.side, explanation: 'Un estrechamiento por encima de los pliegues que da brillo.'),
    Anim3DSpec(id: 'vocal_fry', title: 'Vocal fry', parts: [_A.vocalFolds, _A.glottis], camera: _C.larynxClose, explanation: 'Vibración lenta e irregular, muy relajada.'),
    Anim3DSpec(id: 'distortion_education', title: 'Distorsión (educativo)', parts: [_A.larynx, _A.pharynx, _A.vocalFolds], camera: _C.larynxClose, explanation: 'Distintos recursos de distorsión, mostrados con fines educativos.'),
    Anim3DSpec(id: 'dynamics_airflow', title: 'Volumen y aire', parts: [_A.diaphragm, _A.vocalFolds, _A.lungs], camera: _C.side, explanation: 'Más volumen = más presión de aire y más contacto de los pliegues.'),
    Anim3DSpec(id: 'messa_di_voce', title: 'Messa di voce', parts: [_A.diaphragm, _A.vocalFolds], camera: _C.side, explanation: 'Crecer y apagar en la misma nota.'),
    Anim3DSpec(id: 'phrasing_breath', title: 'Fraseo y respiración', parts: [_A.diaphragm, _A.lungs, _A.lips], camera: _C.front, explanation: 'Dónde respirar y cómo terminar la frase.'),
    Anim3DSpec(id: 'mic_technique', title: 'Técnica de micrófono', parts: [_A.lips, _A.oralCavity], camera: _C.front, explanation: 'Distancia y posición del micrófono según la intensidad.'),
  ];

  static final Map<String, Anim3DSpec> _byId = {for (final s in specs) s.id: s};

  static Anim3DSpec? spec(String id) => _byId[id];

  /// Animaciones de cada tecnica (una por nivel si hay 3; si no, la misma).
  static const _byTechnique = <String, List<String>>{
    'resp_costo': ['breathing_diaphragm', 'ribcage_expansion', 'breathing_diaphragm'],
    'resp_exhalacion': ['airflow_control'],
    'resp_aire_voz': ['airflow_control', 'vocal_folds_phonation', 'vocal_folds_phonation'],
    'resp_fraseo': ['breathing_phrase'],
    'resp_postura': ['posture_alignment', 'posture_alignment', 'ribcage_expansion'],
    'respiracion': ['airflow_control'],
    'calentamiento': ['lip_trill', 'vocal_folds_phonation', 'lip_trill'],
    'trino_labios': ['lip_trill'],
    'trino_lengua': ['tongue_trill'],
    'humming': ['humming_resonance'],
    'semiocluidos': ['semi_occluded_straw'],
    'vocalizaciones': ['vocal_folds_phonation'],
    'resonancia': ['humming_resonance', 'resonance_tract', 'resonance_tract'],
    'timbre': ['resonance_tract'],
    'modificacion_vocalica': ['vowel_modification'],
    'vocal_a': ['vowel_a'],
    'vocal_e': ['vowel_e'],
    'vocal_i': ['vowel_i'],
    'vocal_o': ['vowel_o'],
    'vocal_u': ['vowel_u'],
    'trans_vocalicas': ['vowel_transitions'],
    'lengua': ['tongue_articulation'],
    'mandibula': ['mouth_opening'],
    'labios': ['lip_rounding'],
    'diccion': ['diction_consonants'],
    'agilidad_articulatoria': ['tongue_articulation'],
    'melisma': ['melisma_three_notes', 'melisma_five_notes', 'melisma_advanced'],
    'melisma_penta': ['melisma_advanced'],
    'melisma_saltos': ['melisma_advanced'],
    'melisma_ritmico': ['melisma_advanced'],
    'melisma_improv': ['melisma_advanced'],
    'mordentes': ['ornament_turn'],
    'grupetos': ['ornament_turn'],
    'apoyaturas': ['ornament_turn'],
    'ornamentos': ['ornament_turn'],
    'riffs': ['runs_agility'],
    'runs': ['runs_agility'],
    'rnb_avanzado': ['runs_agility'],
    'agilidad': ['runs_agility'],
    'vibrato': ['vibrato_demonstration'],
    'vib_preparacion': ['vocal_folds_phonation'],
    'vib_reconocer': ['vibrato_demonstration'],
    'vib_explorar': ['vibrato_demonstration'],
    'vib_final': ['vibrato_demonstration'],
    'tono_recto': ['vibrato_demonstration'],
    'vib_alturas': ['vibrato_demonstration'],
    'vib_expresivo': ['vibrato_demonstration'],
    'glissando': ['glissando'],
    'gliss_desc': ['glissando'],
    'gliss_combinado': ['glissando'],
    'sirenas': ['glissando'],
    'portamento': ['portamento'],
    'legato': ['legato', 'staccato', 'staccato'],
    'legato_puro': ['legato'],
    'staccato': ['staccato'],
    'transiciones': ['register_transition'],
    'pasaje': ['register_transition'],
    'saltos_octava': ['register_transition'],
    'uniformidad': ['register_transition'],
    'pecho': ['chest_voice'],
    'cabeza': ['head_voice'],
    'falsete': ['falsetto'],
    'mixta': ['mixed_voice'],
    'belting': ['belting'],
    'belting_inter': ['belting'],
    'belting_avanzado': ['belting'],
    'twang': ['twang'],
    'dinamicas': ['dynamics_airflow', 'dynamics_airflow', 'messa_di_voce'],
    'intensidades': ['dynamics_airflow'],
    'crescendo': ['dynamics_airflow'],
    'diminuendo': ['dynamics_airflow'],
    'messa_di_voce': ['messa_di_voce'],
    'resistencia': ['airflow_control'],
    'raspada': ['twang', 'airflow_control', 'distortion_education'],
    'vocal_fry': ['vocal_fry'],
    'distorsion': ['distortion_education'],
    'microfono': ['mic_technique'],
  };

  static List<String> forTechnique(String techId) => _byTechnique[techId] ?? const ['phrasing_breath'];

  /// Animacion de un ejercicio: la propia o la del nivel de su tecnica.
  static String forExercise(String techId, int level, {String? own}) {
    if (own != null) return own;
    final list = forTechnique(techId);
    return list[level.clamp(0, list.length - 1)];
  }
}

/// Lo que el visor 3D tiene que mostrar.
class AnatomyScene {
  const AnatomyScene({
    required this.animId,
    this.model = AnatomyModel.female,
    this.camera,
    this.speed = 1,
    this.transparency = 0,
    this.selected,
    this.playing = true,
  });
  final String animId;
  final AnatomyModel model;

  /// null: la camara recomendada de la animacion.
  final CameraAngle? camera;
  final double speed;

  /// 0 = piel opaca, 1 = solo estructuras internas.
  final double transparency;
  final AnatomyPart? selected;
  final bool playing;

  AnatomyScene copyWith({AnatomyModel? model, CameraAngle? camera, double? speed, double? transparency, AnatomyPart? selected, bool? playing, String? animId}) =>
      AnatomyScene(
        animId: animId ?? this.animId,
        model: model ?? this.model,
        camera: camera ?? this.camera,
        speed: speed ?? this.speed,
        transparency: transparency ?? this.transparency,
        selected: selected ?? this.selected,
        playing: playing ?? this.playing,
      );
}

/// Motor que dibuja los modelos. Se implementa cuando existan los GLB.
abstract class AnatomyRenderer {
  /// Modelos disponibles (archivo cargado).
  bool supports(AnatomyModel model);

  Widget build(BuildContext context, AnatomyScene scene, {ValueChanged<AnatomyPart>? onSelect});
}

class Anatomy3D {
  /// null mientras no haya modelos: la app muestra el estado "pendiente".
  static AnatomyRenderer? renderer;

  static bool get available => renderer != null;

  static String modelAsset(AnatomyModel model) => 'assets/anatomy/${model.name}.glb';
}
