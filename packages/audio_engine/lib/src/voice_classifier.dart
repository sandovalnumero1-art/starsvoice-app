import 'dart:math' as math;

import 'package:core_models/core_models.dart';

import 'harmonic_analyzer.dart';

/// Registro (mecanismo de produccion) con el que se canto una nota.
enum VoiceRegister {
  pecho('Voz de pecho'),
  mixta('Voz mixta'),
  cabeza('Cabeza / falsete');

  const VoiceRegister(this.label);
  final String label;
}

/// "Peso" de la voz dentro de su familia (ligera -> dramatica).
enum VoiceWeight {
  ligera('Ligera'),
  lirica('Lírica'),
  spinto('Spinto'),
  dramatica('Dramática');

  const VoiceWeight(this.label);
  final String label;
}

/// Clasifica el registro de una nota por sus armonicos: el falsete/voz de
/// cabeza tiene la fundamental mucho mas fuerte que el resto (H1-H2 alto)
/// y pocos armonicos; la voz de pecho es rica en armonicos (H1-H2 bajo).
VoiceRegister classifyRegister(HarmonicProfile p) {
  if (p.h1h2Db >= 11 || p.strongHarmonics <= 3) return VoiceRegister.cabeza;
  if (p.h1h2Db <= 5 && p.strongHarmonics >= 6) return VoiceRegister.pecho;
  return VoiceRegister.mixta;
}

/// Una nota alcanzada en la prueba de rango, con lo que se midio de ella.
class SungNote {
  const SungNote({required this.midi, required this.accuracy, required this.stability, this.timbre});

  final int midi;

  /// 0-100: que tan cerca del centro de la nota se canto.
  final double accuracy;

  /// 0-100: que tan firme se sostuvo (poca oscilacion).
  final double stability;

  final HarmonicProfile? timbre;

  VoiceRegister? get register => timbre == null ? null : classifyRegister(timbre!);
}

/// Rango de notas (MIDI) inclusivo.
class NoteSpan {
  const NoteSpan(this.low, this.high);
  final int low;
  final int high;
}

/// Resultado completo de la clasificacion vocal.
class VoiceClassification {
  const VoiceClassification({
    required this.family,
    required this.subtype,
    required this.confidence,
    required this.weight,
    required this.weightScore,
    required this.brightness,
    required this.familyRanking,
    required this.subtypeRanking,
    required this.fromSinging,
    this.totalRange,
    this.tessitura,
    this.chest,
    this.mix,
    this.head,
    this.passaggio,
    this.speakingF0Hz,
    this.formantDispersionHz,
    this.tentative = false,
    this.forcedVoice = false,
    this.note,
  });

  final VoiceType family;

  /// Nombre del subtipo, igual que en [voiceSubtypeCatalog].
  final String subtype;

  /// 0-1.
  final double confidence;
  final VoiceWeight weight;

  /// 0 = muy ligera, 1 = muy dramatica.
  final double weightScore;

  /// 0 = timbre oscuro/redondo, 1 = brillante/metalico.
  final double brightness;

  /// Probabilidad de cada familia, de mayor a menor.
  final List<(VoiceType, double)> familyRanking;

  /// Subtipos mas afines con su puntaje 0-1, de mayor a menor.
  final List<(String, double)> subtypeRanking;

  /// true si incluye la prueba de rango cantado (mas precisa).
  final bool fromSinging;

  final NoteSpan? totalRange;
  final NoteSpan? tessitura;
  final NoteSpan? chest;
  final NoteSpan? mix;
  final NoteSpan? head;

  /// Primera nota (subiendo) donde se deja la voz de pecho.
  final int? passaggio;
  final double? speakingF0Hz;

  /// Distancia media entre formantes al hablar (ΔF, Hz), si se midio.
  final double? formantDispersionHz;

  /// true si las evidencias no alcanzan para decidir con seguridad (poca
  /// voz util, ruido o dos familias casi empatadas): conviene grabar mas.
  final bool tentative;

  /// true si el tono al hablar no coincide con el color natural de la voz
  /// (el largo del tracto vocal): la persona impostó o forzó la voz. En ese
  /// caso la clasificacion se apoya en el color, no en el tono.
  final bool forcedVoice;

  /// Probabilidad de que sea una voz masculina (bajo/baritono/tenor).
  double get maleProbability => familyRanking
      .where((e) => e.$1 == VoiceType.bajo || e.$1 == VoiceType.baritono || e.$1 == VoiceType.tenor)
      .fold(0.0, (a, e) => a + e.$2);

  /// Observacion extra (p.ej. falsete muy desarrollado).
  final String? note;
}

class _FamilyRef {
  const _FamilyRef(
    this.type,
    this.speechHz,
    this.low,
    this.high,
    this.passaggio,
    this.spacing,
    this.dispersion, {
    required this.male,
  });
  final VoiceType type;

  /// Frecuencia tipica al hablar.
  final double speechHz;

  /// Rango tipico de repertorio (MIDI).
  final int low;
  final int high;

  /// Donde suele terminar la voz de pecho (passaggio superior en hombres,
  /// primer passaggio en mujeres).
  final int passaggio;

  /// Separacion tipica F2-F1 al hablar (tracto vocal mas corto = mas separacion).
  final double spacing;

  /// ΔF tipico al hablar (Hz): tracto vocal de ~18 cm en un bajo a ~14,5 cm
  /// en una soprano (diferencia mayor entre sexos que dentro de cada uno).
  final double dispersion;
  final bool male;
}

// ΔF tipico = c/(2·L) con tractos tipicos (bajo 18,3 cm ... soprano 14,5 cm).
// Rangos de la tabla resumida: Bajo Mi2-Mi4, Baritono Sol2-La♭4, Tenor
// Do3-Do5, Contralto Fa3-Fa5, Mezzo La3-La5, Soprano Do4-Do6.
const _families = [
  _FamilyRef(VoiceType.bajo, 92, 40, 64, 61, 740, 955, male: true),
  _FamilyRef(VoiceType.baritono, 110, 43, 68, 63, 830, 1000, male: true),
  _FamilyRef(VoiceType.tenor, 131, 48, 72, 67, 930, 1040, male: true),
  _FamilyRef(VoiceType.contralto, 170, 53, 77, 66, 1040, 1122, male: false),
  _FamilyRef(VoiceType.mezzosoprano, 192, 57, 81, 65, 1175, 1165, male: false),
  _FamilyRef(VoiceType.soprano, 218, 60, 84, 63, 1300, 1205, male: false),
];

const _subtypeByWeight = {
  VoiceType.bajo: ['Bajo cantante', 'Bajo lírico', 'Bajo dramático', 'Bajo dramático'],
  VoiceType.baritono: ['Barítono ligero', 'Barítono lírico', 'Barítono lírico-spinto', 'Barítono dramático'],
  VoiceType.tenor: ['Tenor ligero (leggiero)', 'Tenor lírico', 'Tenor spinto', 'Tenor dramático'],
  VoiceType.contralto: ['Contralto lírica', 'Contralto lírica', 'Contralto dramática', 'Contralto dramática'],
  VoiceType.mezzosoprano: [
    'Mezzosoprano ligera',
    'Mezzosoprano lírica',
    'Mezzosoprano dramática',
    'Mezzosoprano dramática',
  ],
  VoiceType.soprano: ['Soprano ligera', 'Soprano lírica', 'Soprano spinto', 'Soprano dramática'],
};

const _axisIndex = {
  VoiceType.bajo: 0,
  VoiceType.baritono: 1,
  VoiceType.tenor: 2,
  VoiceType.contralto: 0,
  VoiceType.mezzosoprano: 1,
  VoiceType.soprano: 2,
};

const _maleTypes = {VoiceType.bajo, VoiceType.baritono, VoiceType.tenor};

/// Posicion continua de la voz en la escala de su sexo: 0 = bajo/contralto,
/// 1 = baritono/mezzo, 2 = tenor/soprano (promedio por probabilidad).
double voiceAxisPosition(List<(VoiceType, double)> ranking) {
  if (ranking.isEmpty) return 1;
  final male = _maleTypes.contains(ranking.first.$1);
  var sum = 0.0, w = 0.0;
  for (final (f, p) in ranking) {
    if (_maleTypes.contains(f) != male) continue;
    sum += p * _axisIndex[f]!;
    w += p;
  }
  return w == 0 ? _axisIndex[ranking.first.$1]!.toDouble() : sum / w;
}

/// Semitonos minimos entre la nota mas grave y la mas aguda (voz plena)
/// para que la prueba cuente como cantada. En datos reales, 6 de 17 pruebas
/// terminaron con 0-3 semitonos: la persona no bajo/subio hasta su limite
/// y ese "rango" no dice nada de su tipo de voz.
const minSungSpan = 8;

double _sigmoid(double x) => 1 / (1 + math.exp(-x));

double _semitones(double hz, double refHz) => 12 * math.log(hz / refHz) / math.ln2;

/// Log-verosimilitud con colas pesadas (t de Student, 4 grados): una
/// evidencia muy alejada resta, pero no tanto como para que un solo dato
/// raro (un formante mal medido) tape a todos los demas.
double _robust(double d, double sigma) => -2.5 * math.log(1 + (d / sigma) * (d / sigma) / 4);

/// Clasifica la voz combinando todo lo disponible:
/// - habla: frecuencia fundamental, formantes (largo del tracto vocal) y
///   armonicos (peso y brillo del timbre);
/// - canto (prueba de rango): nota minima/maxima estable, registro de cada
///   nota (pecho/mixta/cabeza por armonicos), passaggio y tesitura comoda.
///
/// Cada familia recibe un puntaje (log-verosimilitud) por cada evidencia;
/// no hay umbrales duros. [formantDispersionHz] (ΔF, ver
/// [formantDispersion]) es la mejor pista del tamaño del tracto vocal; si
/// falta se usa la separacion F2-F1. [speechQuality] (0-1, de
/// [SpeechAnalysisResult.quality]) baja la confianza si la grabacion fue
/// pobre.
///
/// [isMale] y [age] son lo que la persona declaro al registrarse: pista
/// fuerte (no absoluta) de familia, y menos confianza en voces en cambio.
///
/// Con solo habla es una estimacion preliminar; con la prueba de rango es
/// mucho mas confiable. Nunca es un diagnostico absoluto: lo expresa como
/// probabilidades y un porcentaje de confianza.
VoiceClassification classifyVoice({
  double? speakingF0Hz,
  double? formant1Hz,
  double? formant2Hz,
  HarmonicProfile? speechTimbre,
  double? formantDispersionHz,
  double speechQuality = 1,
  bool? isMale,
  int? age,
  bool voiceInconsistent = false,
  int? measuredPassaggio,
  NoteSpan? measuredTessitura,
  List<SungNote> notes = const [],
}) {
  final sorted = List<SungNote>.from(notes)..sort((a, b) => a.midi.compareTo(b.midi));
  final hasNotes = sorted.length >= 3;
  final hasTimbre = sorted.any((n) => n.timbre != null);

  // Registros por nota.
  NoteSpan? spanOf(VoiceRegister r) {
    final m = [
      for (final n in sorted)
        if (n.register == r) n.midi,
    ];
    return m.isEmpty ? null : NoteSpan(m.first, m.last);
  }

  final chest = hasTimbre ? spanOf(VoiceRegister.pecho) : null;
  final mix = hasTimbre ? spanOf(VoiceRegister.mixta) : null;
  final head = hasTimbre ? spanOf(VoiceRegister.cabeza) : null;

  // Passaggio: la primera nota (subiendo) desde la que la voz deja el
  // pecho de forma sostenida (dos notas seguidas fuera de pecho), para
  // que una nota suelta mal clasificada no lo adelante.
  int? passaggio;
  if (chest != null) {
    for (var i = 0; i < sorted.length; i++) {
      final n = sorted[i];
      if (n.midi <= chest.low || n.register == VoiceRegister.pecho || n.register == null) continue;
      final next = i + 1 < sorted.length ? sorted[i + 1] : null;
      if (next == null || next.register != VoiceRegister.pecho) {
        passaggio = n.midi;
        break;
      }
    }
  }

  // La familia se decide por la voz "completa" (pecho + mixta): el falsete
  // de un baritono puede llegar a notas de mezzo y no debe confundirlo.
  final modal = [
    for (final n in sorted)
      if (n.register != VoiceRegister.cabeza) n,
  ];
  // El rango que define la familia es el UTIL: las notas extremas que
  // salieron desafinadas o temblando no cuentan (un "gallito" no hace
  // tenor a un baritono).
  final usable = [
    for (final n in modal)
      if (n.accuracy >= 45 && n.stability >= 35) n,
  ];
  final modalForRange = usable.length >= 3 ? usable : (modal.length >= 3 ? modal : sorted);
  final modalLow = hasNotes ? modalForRange.first.midi : null;
  final modalHigh = hasNotes ? modalForRange.last.midi : null;
  // Cuanto se exploro la voz: con menos de [minSungSpan] semitonos no es
  // una prueba cantada; el rango pesa del todo recien desde 12 (una octava).
  final sungSpan = modalLow == null || modalHigh == null ? 0 : modalHigh - modalLow;
  final hasSinging = hasNotes && sungSpan >= minSungSpan;
  final rangeTrust = ((sungSpan - 4) / 8).clamp(0.0, 1.0);

  final dispersion = formantDispersionHz != null && formantDispersionHz > 600 && formantDispersionHz < 1600
      ? formantDispersionHz
      : null;
  final spacing = (dispersion == null && formant1Hz != null && formant2Hz != null && formant2Hz > formant1Hz)
      ? formant2Hz - formant1Hz
      : null;

  // Voz fingida: el tono al hablar se cambia a voluntad; el largo del
  // tracto vocal (ΔF) casi no. Si el tono no coincide con el que
  // corresponde a ese tracto, se impostó: el tono pierde peso y manda el
  // color. Tambien se detecta hablar en falsete (voz de cabeza al hablar).
  var f0Weight = 1.0;
  var forcedVoice = false;
  double? forcedSemitones;
  // Sexo de la voz: el declarado o, si no, el que dice el tracto (ΔF).
  final maleVoice = isMale ?? (dispersion == null ? null : dispersion < 1075);
  if (speakingF0Hz != null && maleVoice != null) {
    // Tono natural al hablar: ~115 Hz en hombres, ~205 Hz en mujeres, con
    // ~6 semitonos de variacion normal entre personas. Mas alla de eso, la
    // voz se impostó (hablar finito o hacer voz de ogro).
    final mean = maleVoice ? 115.0 : 205.0;
    forcedSemitones = 12 * math.log(speakingF0Hz / mean) / math.ln2;
    final off = forcedSemitones.abs();
    if (off > 6) {
      final x = (off - 6) / 2.5;
      f0Weight = 1 / (1 + x * x);
    }
    if (off >= 7.5) forcedVoice = true;
  }
  // Habla contra canto: el tono natural al hablar queda unos semitonos
  // arriba de la nota mas grave que se canta con voz plena. Hablar muy por
  // encima de eso (o por debajo de lo que se puede cantar) es impostar.
  if (speakingF0Hz != null && hasSinging && modalLow != null) {
    final speechMidi = 69 + 12 * math.log(speakingF0Hz / 440) / math.ln2;
    if (speechMidi > modalLow + 12 || speechMidi < modalLow - 4) {
      f0Weight = math.min(f0Weight, 0.25);
      forcedVoice = true;
      forcedSemitones = speechMidi - (modalLow + 5);
    }
  }
  if (voiceInconsistent) {
    f0Weight = math.min(f0Weight, 0.4);
    forcedVoice = true;
  }
  final speechFalsetto = speechTimbre != null &&
      speakingF0Hz != null &&
      speechTimbre.bestH1H2Db > 12 &&
      speechTimbre.strongHarmonics <= 6 &&
      (maleVoice ?? false) &&
      speakingF0Hz > 165;
  if (speechFalsetto) {
    f0Weight = math.min(f0Weight, 0.25);
    forcedVoice = true;
  }

  // "Color" de la voz: oscuro/redondo (alpha ratio bajo) empuja hacia la
  // familia mas grave de su sexo; brillante/claro hacia la mas aguda.
  // Es una medida de energia por bandas (no de armonicos individuales), por
  // eso aguanta mejor el ruido y la vocal que H1-H2.
  final colorTimbre = speechTimbre ??
      HarmonicProfile.aggregate([
        for (final n in sorted)
          if (n.timbre != null) n.timbre!,
      ]);
  final colorBias = colorTimbre == null ? 0.0 : ((colorTimbre.alphaRatioDb + 16) / 8).clamp(-1.0, 1.0);

  final scores = <double>[];
  for (final f in _families) {
    var s = 0.0;
    // Posicion dentro de su sexo: -1 grave, 0 media, +1 aguda.
    final pos = switch (f.type) {
      VoiceType.bajo || VoiceType.contralto => -1.0,
      VoiceType.baritono || VoiceType.mezzosoprano => 0.0,
      _ => 1.0,
    };
    // El brillo del espectro depende mucho del microfono de cada celular:
    // casi no decide la familia (antes todos los usuarios de un mismo
    // telefono salian iguales).
    s += 0.12 * colorBias * pos;
    // Sexo declarado al registrarse: decide la familia. Un hombre nunca
    // sale "soprano": si canta agudo es contratenor (ver mas abajo).
    if (isMale != null && f.male != isMale) s += -40.0;
    if (speakingF0Hz != null) {
      final d = _semitones(speakingF0Hz, f.speechHz);
      s += _robust(d, 2.0) * (hasSinging ? 0.7 : 1.0) * f0Weight;
    }
    if (dispersion != null) {
      // Largo del tracto vocal: el rasgo fisico del color de la voz.
      // Separa muy bien hombres de mujeres, pero dentro de un mismo sexo
      // varia mas entre personas que entre tipos de voz: peso moderado.
      s += _robust(dispersion - f.dispersion, 45) * (hasSinging ? 0.5 : 0.8) * (forcedVoice ? 1.6 : 1.0);
    }
    if (spacing != null) {
      final d = (spacing - f.spacing) / 120;
      s += -(d * d) / 2 * 0.35;
    }
    if (modalLow != null && modalHigh != null) {
      var dLow = (modalLow - f.low).toDouble();
      var dHigh = (modalHigh - f.high).toDouble();
      // Sin entrenamiento es normal no llegar a los extremos del rango
      // tipico: se penaliza menos quedarse corto que pasarse.
      if (dLow > 0) dLow *= 0.7;
      if (dHigh < 0) dHigh *= 0.45;
      // En hombres el grave (largo de las cuerdas) pesa mas que el agudo,
      // que depende del entrenamiento y se confunde con el falsete.
      final (wl, wh) = f.male ? (0.75, 0.2) : (0.6, 0.4);
      s += -(dLow * dLow * wl + dHigh * dHigh * wh) / (2 * 3 * 3) * 1.2 * rangeTrust;
    }
    // Passaggio medido con la sirena: el dato que mas usa un profesor.
    final pas = measuredPassaggio ?? passaggio;
    if (pas != null) {
      final d = (pas - f.passaggio).toDouble();
      s += -(d * d) / (2 * 2.5 * 2.5) * (measuredPassaggio != null ? 1.6 : 0.8 * rangeTrust);
    }
    // Tesitura medida (donde la voz esta comoda): el centro de la familia.
    if (measuredTessitura != null) {
      final c = (measuredTessitura.low + measuredTessitura.high) / 2;
      final d = c - (f.low + f.high) / 2;
      s += -(d * d) / (2 * 2.5 * 2.5) * 1.0;
    }
    scores.add(s);
  }

  final maxScore = scores.reduce(math.max);
  final exps = [for (final s in scores) math.exp(s - maxScore)];
  final sum = exps.reduce((a, b) => a + b);
  final ranking = [for (var i = 0; i < _families.length; i++) (_families[i].type, exps[i] / sum)]
    ..sort((a, b) => b.$2.compareTo(a.$2));
  final top = ranking.first.$1;
  final ref = _families.firstWhere((f) => f.type == top);

  // Escala continua de la voz dentro de su sexo (0 grave ... 2 aguda): una
  // voz pegada al bajo es un baritono del lado grave (dramatico), nunca uno
  // ligero. Asi el subtipo no salta por encima de los tipos intermedios.
  // Solo cuenta si la segunda familia es la VECINA y tiene peso real: una
  // vecina mas grave empuja hacia lo dramatico, una mas aguda hacia lo
  // ligero; sin vecina cerca decide el timbre.
  var positionWeight = 0.5;
  if (ranking.length > 1 && _maleTypes.contains(ranking[1].$1) == ref.male) {
    final dir = _axisIndex[ranking[1].$1]! - _axisIndex[top]!;
    if (dir.abs() == 1) {
      final strength = ((ranking[1].$2 - 0.15) / 0.3).clamp(0.0, 1.0);
      positionWeight = 0.5 - dir * 0.45 * strength;
    }
  }

  // Peso y brillo del timbre (preferentemente de las notas en voz de pecho).
  final chestTimbres = [
    for (final n in sorted)
      if (n.register == VoiceRegister.pecho && n.timbre != null) n.timbre!,
  ];
  final timbre = HarmonicProfile.aggregate(chestTimbres) ?? speechTimbre;
  var weightScore = 0.5;
  var brightness = 0.5;
  if (timbre != null) {
    final refH1H2 = ref.male ? 3.0 : 6.0;
    // Con canto se usan las notas de pecho (H1-H2 crudo, como siempre);
    // al hablar, H1*-H2* corregido por formantes si se pudo medir.
    final h1h2 = chestTimbres.isNotEmpty ? timbre.h1h2Db : timbre.bestH1H2Db;
    final density = -(h1h2 - refH1H2) / 5;
    final darkness = -(timbre.alphaRatioDb + 16) / 6;
    final ring = (timbre.ringDb + 18) / 6;
    var lowness = 0.0;
    if (hasSinging && modalLow != null) {
      lowness = (ref.low - modalLow) / 4;
    } else if (speakingF0Hz != null) {
      // Solo habla: mas grave que lo tipico de su familia = mas peso.
      lowness = -_semitones(speakingF0Hz, ref.speechHz) / 3;
    }
    // Tracto mas largo que lo tipico de la familia = timbre mas oscuro/pesado.
    final tract = dispersion == null ? 0.0 : (ref.dispersion - dispersion) / 40;
    // El color manda: oscuridad del espectro, largo del tracto y zona
    // grave. H1-H2 (un par de armonicos) solo aporta un poco.
    // Peso (ligero/lirico/dramatico): manda lo que no depende del
    // microfono (donde cae tu voz dentro de su familia y el largo del
    // tracto); el brillo y el anillo del espectro solo matizan.
    weightScore = _sigmoid(0.3 * density + 0.15 * darkness + 0.1 * ring + 1.0 * lowness + 0.9 * tract);
    final slope = timbre.slopeDbPerOctave == 0 ? 0.0 : (timbre.slopeDbPerOctave + 10) / 4;
    brightness = _sigmoid((timbre.alphaRatioDb + 16) / 5 + 0.4 * slope - 0.3 * tract);
  } else if (hasSinging && modalLow != null) {
    weightScore = _sigmoid((ref.low - modalLow) / 3);
  }
  // Peso final: donde cae la voz en la escala (respecto de las familias
  // vecinas) + el timbre. Coherente: el limite bajo/baritono da "bajo
  // cantante" o "baritono dramatico", no "baritono ligero".
  weightScore = 0.55 * positionWeight + 0.45 * weightScore;
  final weightIndex = weightScore < 0.35
      ? 0
      : weightScore < 0.55
      ? 1
      : weightScore < 0.72
      ? 2
      : 3;
  final weight = VoiceWeight.values[weightIndex];

  var subtype = _subtypeByWeight[top]![weightIndex];
  String? note;
  final high = sorted.isEmpty ? null : sorted.last.midi;
  if (top == VoiceType.tenor && weightIndex == 0 && (modalHigh ?? 0) >= 74) subtype = 'Tenorino / tenor altino';
  if (top == VoiceType.baritono && weightIndex == 0 && (modalLow ?? 0) >= 46 && (modalHigh ?? 0) >= 69) {
    subtype = 'Barítono Martin';
  }
  if (top == VoiceType.bajo) {
    if ((modalLow ?? 99) <= 38 && weightIndex >= 2) subtype = 'Bajo profundo (basso profondo)';
    if (ranking.length > 1 && ranking[1].$1 == VoiceType.baritono && ranking[1].$2 > 0.3) subtype = 'Bajo-barítono';
  }
  if (top == VoiceType.soprano && weightIndex <= 1 && (high ?? 0) >= 88) subtype = 'Soprano lírica de coloratura';
  // Hombre que canta en tesitura de contralto/mezzo/soprano: contratenor.
  // Se mira la zona cantada entera (pecho o cabeza): si lo comodo esta por
  // encima de un tenor, la etiqueta correcta es la de contratenor.
  final sungLow = sorted.isEmpty ? null : sorted.first.midi;
  if (ref.male && hasSinging && high != null && sungLow != null && high >= 77 && sungLow >= 50) {
    subtype = high >= 84
        ? 'Contratenor soprano'
        : high >= 80
        ? 'Contratenor mezzo'
        : 'Contratenor alto (altista)';
    note = 'Cantás cómodo en una tesitura aguda para una voz masculina: tu clasificación es la de contratenor.';
  }
  if (!hasSinging && top == VoiceType.tenor && (speakingF0Hz ?? 0) >= 150 && (dispersion ?? 9999) < 1075) {
    note =
        'Hablás agudo para una voz masculina: si cantás cómodo en falsete, podrías ser contratenor. '
        'La prueba de rango lo confirma.';
  }
  if (ref.male && head != null && head.high >= 72) {
    note =
        'Tenés un registro de cabeza/falsete desarrollado hasta ${midiToNoteName(head.high)}: '
        'en ese registro tu tesitura es propia de un contratenor.';
  }

  // Subtipos mas afines: el elegido, el de peso vecino y el de la 2a familia.
  final pTop = ranking.first.$2;
  final subtypeScores = <String, double>{subtype: pTop};
  final neighborIndex = weightScore < [0.175, 0.45, 0.635, 0.86][weightIndex] ? weightIndex - 1 : weightIndex + 1;
  if (neighborIndex >= 0 && neighborIndex <= 3) {
    final neighbor = _subtypeByWeight[top]![neighborIndex];
    subtypeScores.putIfAbsent(neighbor, () => pTop * 0.55);
  }
  if (ranking.length > 1) {
    final second = _subtypeByWeight[ranking[1].$1]![weightIndex];
    subtypeScores.putIfAbsent(second, () => ranking[1].$2);
  }
  final subtypeRanking = subtypeScores.entries.map((e) => (e.key, e.value)).toList()
    ..sort((a, b) => b.$2.compareTo(a.$2));

  if (forcedVoice) {
    note = (forcedSemitones ?? 0) < 0
        ? 'Detectamos que hablaste más grave de lo natural para tu voz. Para clasificarte usamos el color real de tu voz (el largo de tu tracto vocal), que no se puede fingir.'
        : 'Detectamos que hablaste más agudo de lo natural para tu voz. Para clasificarte usamos el color real de tu voz (el largo de tu tracto vocal), que no se puede fingir.';
  }

  // Confianza: probabilidad de la familia, rebajada si hay pocos datos.
  var confidence = pTop;
  if (!hasSinging && ref.male) confidence = math.min(confidence, 0.5);
  if (!hasSinging) confidence *= 0.85 * (0.55 + 0.45 * speechQuality.clamp(0.0, 1.0));
  if (!hasSinging && dispersion == null && spacing == null) confidence *= 0.9;
  if (hasSinging && sorted.length < 6) confidence *= 0.9;
  if (speakingF0Hz == null && hasSinging) confidence *= 0.92;
  if (age != null && age < 15) {
    confidence *= 0.75;
    note ??=
        'Tu voz todavía está cambiando: el tipo de voz puede variar en los próximos años. '
        'Repetí la prueba cada tanto.';
  } else if (age != null && age < 18) {
    confidence *= 0.9;
  }

  return VoiceClassification(
    family: top,
    subtype: subtype,
    confidence: confidence.clamp(0.0, 0.97),
    weight: weight,
    weightScore: weightScore,
    brightness: brightness,
    familyRanking: ranking,
    subtypeRanking: subtypeRanking.take(3).toList(),
    fromSinging: hasSinging,
    totalRange: hasSinging ? NoteSpan(sorted.first.midi, sorted.last.midi) : null,
    tessitura: measuredTessitura ?? (hasSinging ? _tessitura(modalForRange) : null),
    chest: chest,
    mix: mix,
    head: head,
    passaggio: measuredPassaggio ?? passaggio,
    speakingF0Hz: speakingF0Hz,
    formantDispersionHz: dispersion,
    forcedVoice: forcedVoice,
    // Con voces reales (VocalSet, 11 hombres) la voz hablada NO separa
    // bajo / baritono / tenor: acierta el tipo 6 de 11 y "entre cuales
    // dos" 9 de 11. Sin la prueba cantada, en hombres el resultado es
    // siempre tentativo.
    tentative:
        (!hasSinging && ref.male) ||
        confidence < (hasSinging ? 0.35 : 0.4) ||
        (ranking.length > 1 && ranking.first.$2 - ranking[1].$2 < 0.12),
    note: note,
  );
}

/// Tesitura comoda: la ventana de notas contiguas (~55% del rango) donde
/// la voz sono mas afinada y estable.
NoteSpan _tessitura(List<SungNote> notes) {
  if (notes.length <= 3) return NoteSpan(notes.first.midi, notes.last.midi);
  final k = math.max(3, (notes.length * 0.55).round());
  var bestStart = 0;
  var bestScore = -1.0;
  for (var i = 0; i + k <= notes.length; i++) {
    var q = 0.0;
    for (var j = i; j < i + k; j++) {
      q += 0.55 * notes[j].stability + 0.45 * notes[j].accuracy;
    }
    // A igual calidad, la tesitura suele estar en la zona media-grave.
    final centerBias = -((i + k / 2) / notes.length - 0.45).abs() * 8;
    final score = q / k + centerBias;
    if (score > bestScore) {
      bestScore = score;
      bestStart = i;
    }
  }
  return NoteSpan(notes[bestStart].midi, notes[bestStart + k - 1].midi);
}
