import 'dart:convert';
import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n.dart';

/// Nombres de los tipos de voz en el idioma actual.
Map<VoiceType, String> get voiceTypeLabels => {
  VoiceType.bajo: t('Bajo'),
  VoiceType.baritono: t('Barítono'),
  VoiceType.tenor: t('Tenor'),
  VoiceType.contralto: t('Contralto'),
  VoiceType.mezzosoprano: t('Mezzosoprano'),
  VoiceType.soprano: t('Soprano'),
};

/// El tipo de voz a mostrar: siempre UN tipo (el mas probable).
///  - el subtipo (p.ej. "Barítono lírico") solo con la prueba cantada,
///    confianza alta y sin otra familia cerca;
///  - si no, la familia ("Barítono"). La alternativa se muestra aparte
///    ([closeAlternative]).
String honestVoiceLabel({
  required VoiceType family,
  required String subtype,
  required double confidence,
  required bool fromSinging,
  VoiceType? second,
  double? topProb,
  double? secondProb,
}) {
  // Siempre el subtipo concreto (p.ej. "Barítono lírico").
  return t(subtype);
}

/// Segunda familia a mencionar ("También podría ser bajo"): si esta cerca,
/// o si es un hombre medido solo hablando (con cantantes reales, el habla
/// no alcanza para separar bajo, barítono y tenor).
VoiceType? closeAlternative(VoiceClassification c) {
  final r = c.familyRanking;
  if (r.length < 2) return null;
  const male = {VoiceType.bajo, VoiceType.baritono, VoiceType.tenor};
  final maleSpeechOnly = !c.fromSinging && male.contains(c.family) && male.contains(r[1].$1);
  if (maleSpeechOnly || isBetweenTwo(second: r[1].$1, topProb: r.first.$2, secondProb: r[1].$2)) return r[1].$1;
  return null;
}

/// true si la segunda familia esta demasiado cerca para afirmar una sola.
bool isBetweenTwo({VoiceType? second, double? topProb, double? secondProb}) =>
    second != null && topProb != null && secondProb != null && (secondProb >= 0.3 || topProb - secondProb < 0.25);

/// [honestVoiceLabel] para una clasificacion recien hecha.
String honestLabelFor(VoiceClassification c) {
  final r = c.familyRanking;
  return honestVoiceLabel(
    family: c.family,
    subtype: c.subtype,
    confidence: c.confidence,
    fromSinging: c.fromSinging,
    second: r.length > 1 ? r[1].$1 : null,
    topProb: r.isEmpty ? null : r.first.$2,
    secondProb: r.length > 1 ? r[1].$2 : null,
  );
}

/// Ultima clasificacion vocal detallada (subtipo, tesitura...), guardada
/// en el dispositivo. La base de datos solo guarda la familia (6 tipos);
/// el detalle vive aca para mostrarlo en Inicio sin migrar el esquema.
class StoredVoiceProfile {
  const StoredVoiceProfile({
    required this.subtype,
    required this.family,
    required this.confidence,
    required this.fromSinging,
    this.tessituraLow,
    this.tessituraHigh,
    this.speakingF0Hz,
    this.dispersionHz,
    this.secondFamily,
    this.topProb,
    this.secondProb,
  });

  final String subtype;
  final VoiceType family;
  final double confidence;
  final bool fromSinging;
  final int? tessituraLow;
  final int? tessituraHigh;

  /// Tono al hablar y ΔF del tracto (para combinar con pruebas nuevas).
  final double? speakingF0Hz;
  final double? dispersionHz;

  /// Segunda familia mas probable y las probabilidades (para no afirmar
  /// un solo tipo cuando hay dos muy cerca).
  final VoiceType? secondFamily;
  final double? topProb;
  final double? secondProb;

  /// Si solo se midio hablando, se aclara que es un adelanto.
  String get label {
    final l = honestVoiceLabel(
      family: family,
      subtype: subtype,
      confidence: confidence,
      fromSinging: fromSinging,
      second: secondFamily,
      topProb: topProb,
      secondProb: secondProb,
    );
    return fromSinging ? l : t('{v} (adelanto)', {'v': l});
  }
}

/// Una prueba guardada en el historial: probabilidades por familia, si fue
/// cantada y su subtipo.
class VoiceTake {
  const VoiceTake({required this.ranking, required this.fromSinging, required this.subtype});
  final Map<VoiceType, double> ranking;
  final bool fromSinging;
  final String subtype;

  VoiceType get top => ranking.entries.reduce((a, b) => a.value >= b.value ? a : b).key;

  Map<String, Object> toJson() => {
    'r': {for (final e in ranking.entries) e.key.name: e.value},
    's': fromSinging,
    'sub': subtype,
  };

  static VoiceTake fromJson(Map<String, dynamic> j) => VoiceTake(
    ranking: {
      for (final e in (j['r'] as Map<String, dynamic>).entries) VoiceType.values.byName(e.key): (e.value as num).toDouble(),
    },
    fromSinging: j['s'] as bool? ?? false,
    subtype: j['sub'] as String,
  );
}

/// Tipo de voz con TODAS las pruebas: una sola toma puede variar (no bajaste
/// tanto, voz cansada o tensa), asi que el tipo sale del conjunto. Las
/// cantadas pesan mas que las habladas, las recientes un poco mas, y el tipo
/// que confirmaste vos ("¿Acertó?") pesa fuerte.
/// Devuelve cada familia con su peso normalizado, de mayor a menor.
List<(VoiceType, double)> voiceConsensus(List<VoiceTake> takes, {VoiceType? confirmed}) {
  // El tipo lo definen las pruebas CANTADAS. Hablando no se separan bien
  // los tipos (con cantantes reales casi no hay relacion): si hay alguna
  // cantada, las habladas casi no cuentan. La antiguedad se cuenta dentro
  // de cada clase, asi muchas pruebas habladas no "envejecen" a las cantadas.
  final anySung = takes.any((tk) => tk.fromSinging);
  final score = <VoiceType, double>{};
  var sungAge = 0, speechAge = 0;
  for (var i = takes.length - 1; i >= 0; i--) {
    final tk = takes[i];
    final w = tk.fromSinging
        ? math.pow(0.85, sungAge++).toDouble()
        : (anySung ? 0.03 : 0.2) * math.pow(0.85, speechAge++);
    tk.ranking.forEach((f, p) => score[f] = (score[f] ?? 0) + w * p);
  }
  if (confirmed != null) score[confirmed] = (score[confirmed] ?? 0) + 5;
  final total = score.values.fold(0.0, (a, b) => a + b);
  if (total == 0) return const [];
  final out = [for (final e in score.entries) (e.key, e.value / total)]..sort((a, b) => b.$2.compareTo(a.$2));
  return out;
}

/// Se guardan hasta 8 pruebas cantadas y 4 habladas. Una hablada nunca
/// borra una cantada: antes, con 6 en total, unas pocas pruebas habladas
/// borraban todas las cantadas y el tipo pasaba a ser el del habla.
void trimVoiceHistory(List<VoiceTake> takes) {
  for (final sung in [true, false]) {
    final max = sung ? 8 : 4;
    while (takes.where((tk) => tk.fromSinging == sung).length > max) {
      takes.removeAt(takes.indexWhere((tk) => tk.fromSinging == sung));
    }
  }
}

/// Subtipo estable: entre las pruebas que dieron este tipo, el subtipo que
/// mas se repite en las CANTADAS (si no hay, en las habladas); si empatan,
/// el mas reciente. Asi una toma suelta no lo cambia.
String stableSubtype(List<VoiceTake> takes, VoiceType family) {
  final matching = [for (final tk in takes) if (tk.top == family) tk];
  final sung = matching.where((tk) => tk.fromSinging).toList();
  var pool = sung.isNotEmpty ? sung : matching;
  // Las pruebas recuperadas de la nube solo traen la familia ("Bajo"): si
  // hay un subtipo concreto medido, gana ese.
  final specific = pool.where((tk) => tk.subtype != _familyEs[family]).toList();
  if (specific.isNotEmpty) pool = specific;
  if (pool.isEmpty) return _familyEs[family]!;
  final count = <String, int>{};
  final last = <String, int>{};
  for (var i = 0; i < pool.length; i++) {
    count[pool[i].subtype] = (count[pool[i].subtype] ?? 0) + 1;
    last[pool[i].subtype] = i;
  }
  return count.keys.reduce((a, b) {
    final ca = count[a]!, cb = count[b]!;
    if (ca != cb) return ca > cb ? a : b;
    return last[a]! > last[b]! ? a : b;
  });
}

const _familyEs = {
  VoiceType.bajo: 'Bajo',
  VoiceType.baritono: 'Barítono',
  VoiceType.tenor: 'Tenor',
  VoiceType.contralto: 'Contralto',
  VoiceType.mezzosoprano: 'Mezzosoprano',
  VoiceType.soprano: 'Soprano',
};

class VoiceProfileStore {
  static const _key = 'voice_classification_v1';
  static const _historyKey = 'voice_history_v1';
  static const _confirmedKey = 'voice_confirmed_v1';
  static const _restoredKey = 'voice_cloud_restore_v1';

  /// true si ya se intento recuperar las pruebas cantadas de la nube.
  static Future<bool> restoreDone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_restoredKey) ?? false;
  }

  /// Si el historial del telefono no tiene ninguna prueba cantada pero la
  /// nube si (se habian borrado, o es otro celular), se recuperan.
  static Future<void> restoreSung(List<VoiceTypeEstimate> cloud) async {
    final prefs = await SharedPreferences.getInstance();
    final takes = await history();
    final sung = [
      for (final e in cloud)
        if (e.basis != EstimateBasis.habla) e,
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    if (!takes.any((tk) => tk.fromSinging) && sung.isNotEmpty) {
      final all = [
        for (final e in sung.length > 8 ? sung.sublist(sung.length - 8) : sung)
          VoiceTake(ranking: {e.estimatedType: 0.8}, fromSinging: true, subtype: _familyEs[e.estimatedType]!),
        ...takes,
      ];
      trimVoiceHistory(all);
      await prefs.setString(_historyKey, jsonEncode([for (final tk in all) tk.toJson()]));
      await _write(all, previous: await load());
    }
    await prefs.setBool(_restoredKey, true);
  }

  /// Cambia cada vez que se guarda el perfil (para refrescar pantallas).
  static final changes = ValueNotifier<int>(0);

  static Future<List<VoiceTake>> history() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_historyKey);
      if (raw == null) return [];
      return [for (final j in jsonDecode(raw) as List) VoiceTake.fromJson(j as Map<String, dynamic>)];
    } catch (_) {
      return [];
    }
  }

  static Future<VoiceType?> confirmed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getString(_confirmedKey);
      return v == null ? null : VoiceType.values.byName(v);
    } catch (_) {
      return null;
    }
  }

  /// Tu tipo de voz real (lo dijiste en "¿Acertó?"): pesa fuerte en el tipo
  /// guardado.
  static Future<void> confirm(VoiceType family) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_confirmedKey, family.name);
    await _rebuild();
  }

  static Future<void> save(VoiceClassification c) async {
    final prefs = await SharedPreferences.getInstance();
    final previous = await load();
    final takes = await history();
    // Primera vez con historial: la prueba anterior entra como punto de partida.
    if (takes.isEmpty && previous != null) {
      takes.add(
        VoiceTake(
          ranking: {
            previous.family: previous.topProb ?? 0.7,
            if (previous.secondFamily != null && previous.secondFamily != previous.family)
              previous.secondFamily!: previous.secondProb ?? 0.2,
          },
          fromSinging: previous.fromSinging,
          subtype: previous.subtype,
        ),
      );
    }
    takes.add(
      VoiceTake(
        ranking: {for (final (f, p) in c.familyRanking) f: p},
        fromSinging: c.fromSinging,
        subtype: c.subtype,
      ),
    );
    trimVoiceHistory(takes);
    await prefs.setString(_historyKey, jsonEncode([for (final tk in takes) tk.toJson()]));
    await _write(
      takes,
      latest: c,
      previous: previous,
    );
  }

  static Future<void> _rebuild() async {
    final takes = await history();
    if (takes.isEmpty) return;
    await _write(takes, previous: await load());
  }

  static Future<void> _write(List<VoiceTake> takes, {VoiceClassification? latest, StoredVoiceProfile? previous}) async {
    final prefs = await SharedPreferences.getInstance();
    final ranking = voiceConsensus(takes, confirmed: await confirmed());
    if (ranking.isEmpty) return;
    final family = ranking.first.$1;
    final subtype = stableSubtype(takes, family);
    final sung = latest?.fromSinging ?? false;
    await prefs.setString(
      _key,
      jsonEncode({
        'subtype': subtype,
        'family': family.name,
        'confidence': ranking.first.$2,
        'fromSinging': takes.any((tk) => tk.fromSinging),
        // La tesitura sale de la ultima prueba cantada.
        'tessituraLow': sung ? latest!.tessitura?.low : previous?.tessituraLow,
        'tessituraHigh': sung ? latest!.tessitura?.high : previous?.tessituraHigh,
        // Si la prueba nueva no trae habla, se conserva la de antes.
        'speakingF0Hz': latest?.speakingF0Hz ?? previous?.speakingF0Hz,
        'dispersionHz': latest?.formantDispersionHz ?? previous?.dispersionHz,
        'secondFamily': ranking.length > 1 ? ranking[1].$1.name : null,
        'topProb': ranking.first.$2,
        'secondProb': ranking.length > 1 ? ranking[1].$2 : null,
        'takes': takes.length,
      }),
    );
    changes.value++;
  }

  static Future<StoredVoiceProfile?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return StoredVoiceProfile(
        subtype: json['subtype'] as String,
        family: VoiceType.values.byName(json['family'] as String),
        confidence: (json['confidence'] as num).toDouble(),
        fromSinging: json['fromSinging'] as bool? ?? false,
        tessituraLow: json['tessituraLow'] as int?,
        tessituraHigh: json['tessituraHigh'] as int?,
        speakingF0Hz: (json['speakingF0Hz'] as num?)?.toDouble(),
        dispersionHz: (json['dispersionHz'] as num?)?.toDouble(),
        secondFamily: json['secondFamily'] == null ? null : VoiceType.values.byName(json['secondFamily'] as String),
        topProb: (json['topProb'] as num?)?.toDouble(),
        secondProb: (json['secondProb'] as num?)?.toDouble(),
      );
    } catch (_) {
      return null;
    }
  }
}
