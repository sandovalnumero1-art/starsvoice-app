import 'dart:convert';

import 'package:core_models/core_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'voice_profile_store.dart';

/// Que tan respaldada esta la clasificacion de un cantante.
enum Certainty {
  /// Clasificacion ampliamente aceptada (formacion clasica o estudios).
  documentada,

  /// Estimada a partir de grabaciones; razonable pero no oficial.
  estimada,

  /// Hay opiniones distintas; no se presenta como definitiva.
  discutida,
}

/// Una cancion para practicar: titulo y dificultad (1 facil - 3 dificil).
typedef PracticeSong = (String title, int difficulty);

/// Ficha de un cantante de referencia. Los rangos son aproximados, a partir
/// de grabaciones: no son mediciones oficiales.
class SingerRef {
  const SingerRef({
    required this.name,
    required this.family,
    required this.typeLabel,
    required this.certainty,
    required this.tessLow,
    required this.tessHigh,
    required this.weight,
    required this.genres,
    required this.style,
    required this.techniques,
    required this.songs,
    this.altFamily,
    this.certaintyNote,
    this.registers = const [],
  });

  final String name;
  final VoiceType family;

  /// Otra clasificacion posible (si es discutida).
  final VoiceType? altFamily;
  final String typeLabel;
  final Certainty certainty;
  final String? certaintyNote;

  /// Zona comoda aproximada (MIDI, Do4 = 60).
  final int tessLow, tessHigh;

  /// Peso de la voz: 0 ligera, 1 lirica, 2 dramatica / con mucho cuerpo.
  final int weight;
  final List<String> genres;

  /// Caracteristicas de su interpretacion.
  final String style;

  /// Registros que mas usa.
  final List<String> registers;

  /// Ids de tecnicas de la academia relacionadas con su estilo.
  final List<String> techniques;
  final List<PracticeSong> songs;

  String get initials {
    final p = name.split(' ').where((w) => w.isNotEmpty).toList();
    return p.length == 1 ? p.first.substring(0, 2).toUpperCase() : '${p.first[0]}${p.last[0]}'.toUpperCase();
  }
}

const singerGenres = ['Pop', 'Soul', 'R&B', 'Rock', 'Jazz', 'Gospel', 'Balada', 'Folklore', 'Clásico', 'Country'];

const singers = <SingerRef>[
  SingerRef(
    name: 'Teddy Swims',
    family: VoiceType.baritono,
    altFamily: VoiceType.tenor,
    typeLabel: 'Voz masculina media-aguda',
    certainty: Certainty.discutida,
    certaintyNote: 'Se lo describe como barítono agudo o como tenor; no hay una clasificación aceptada.',
    tessLow: 47,
    tessHigh: 69,
    weight: 2,
    genres: ['Soul', 'R&B', 'Pop', 'Country'],
    style: 'Soul intenso y expresivo, con mucho cuerpo, melismas y una textura áspera característica.',
    registers: ['Pecho potente', 'Voz mixta'],
    techniques: ['fraseo', 'melisma', 'dinamicas', 'belting', 'raspada'],
    songs: [('The Door', 2), ('Bad Dreams', 2), ('Lose Control', 3)],
  ),
  SingerRef(
    name: 'John Newman',
    family: VoiceType.tenor,
    typeLabel: 'Tenor (estimado)',
    certainty: Certainty.estimada,
    tessLow: 50,
    tessHigh: 71,
    weight: 2,
    genres: ['Soul', 'Pop'],
    style: 'Soul-pop con proyección enérgica, fraseo intenso y cambios fuertes de intensidad.',
    registers: ['Pecho', 'Voz mixta brillante'],
    techniques: ['fraseo', 'belting', 'dinamicas', 'agilidad', 'mixta'],
    songs: [('Cheating', 2), ('Come and Get It', 2), ('Love Me Again', 3)],
  ),
  SingerRef(
    name: 'Bruno Mars',
    family: VoiceType.tenor,
    typeLabel: 'Tenor ligero-lírico (estimado)',
    certainty: Certainty.estimada,
    tessLow: 50,
    tessHigh: 72,
    weight: 1,
    genres: ['Pop', 'Funk', 'R&B', 'Soul'],
    style: 'Agudos brillantes, falsete limpio, runs rápidos y mucho ritmo.',
    registers: ['Voz mixta', 'Falsete'],
    techniques: ['falsete', 'runs', 'melisma', 'agilidad', 'transiciones'],
    songs: [('Just the Way You Are', 2), ('Talking to the Moon', 2), ('When I Was Your Man', 3), ('Versace on the Floor', 3)],
  ),
  SingerRef(
    name: 'The Weeknd',
    family: VoiceType.tenor,
    typeLabel: 'Tenor ligero (estimado)',
    certainty: Certainty.estimada,
    tessLow: 52,
    tessHigh: 74,
    weight: 0,
    genres: ['R&B', 'Pop'],
    style: 'Voz liviana y aguda, mucho falsete y voz de cabeza, adornos y runs suaves.',
    registers: ['Voz de cabeza', 'Falsete'],
    techniques: ['falsete', 'cabeza', 'runs', 'ornamentos', 'mixta'],
    songs: [('Blinding Lights', 2), ('Save Your Tears', 2), ('Earned It', 3), ('Call Out My Name', 3)],
  ),
  SingerRef(
    name: 'Michael Bublé',
    family: VoiceType.baritono,
    typeLabel: 'Barítono lírico (estimado)',
    certainty: Certainty.estimada,
    tessLow: 45,
    tessHigh: 66,
    weight: 1,
    genres: ['Jazz', 'Pop', 'Balada'],
    style: 'Crooner: legato cálido, fraseo relajado de swing y vibrato controlado.',
    registers: ['Pecho cálido', 'Voz mixta'],
    techniques: ['fraseo', 'legato', 'dinamicas', 'pecho', 'vibrato'],
    songs: [('Everything', 2), ('Home', 2), ("Haven't Met You Yet", 2), ('Feeling Good', 3)],
  ),
  SingerRef(
    name: 'Freddie Mercury',
    family: VoiceType.tenor,
    altFamily: VoiceType.baritono,
    typeLabel: 'Cantaba en zona de tenor',
    certainty: Certainty.discutida,
    certaintyNote: 'Cantaba en la zona del tenor, pero un estudio acústico de 2016 sugiere que su voz era de barítono.',
    tessLow: 48,
    tessHigh: 72,
    weight: 2,
    genres: ['Rock', 'Pop'],
    style: 'Interpretación teatral, dinámicas extremas, articulación muy clara y vibrato rápido.',
    registers: ['Pecho', 'Voz mixta', 'Falsete'],
    techniques: ['dinamicas', 'fraseo', 'vibrato', 'belting', 'transiciones'],
    songs: [('Love of My Life', 2), ("Don't Stop Me Now", 3), ('Bohemian Rhapsody', 3)],
  ),
  SingerRef(
    name: 'Sam Smith',
    family: VoiceType.tenor,
    typeLabel: 'Tenor (estimado)',
    certainty: Certainty.estimada,
    tessLow: 52,
    tessHigh: 72,
    weight: 1,
    genres: ['Pop', 'Soul'],
    style: 'Transiciones muy suaves a falsete, melismas delicados y mucha emoción.',
    registers: ['Voz mixta', 'Falsete'],
    techniques: ['falsete', 'transiciones', 'melisma', 'cabeza', 'vibrato'],
    songs: [('Stay With Me', 2), ('Too Good at Goodbyes', 2), ("Writing's on the Wall", 3)],
  ),
  SingerRef(
    name: 'Luis Miguel',
    family: VoiceType.tenor,
    typeLabel: 'Tenor lírico (estimado)',
    certainty: Certainty.estimada,
    tessLow: 50,
    tessHigh: 72,
    weight: 1,
    genres: ['Balada', 'Pop'],
    style: 'Bolero y balada con legato impecable, vibrato elegante y agudos sostenidos.',
    registers: ['Pecho', 'Voz mixta'],
    techniques: ['legato', 'vibrato', 'fraseo', 'dinamicas', 'belting'],
    songs: [('Contigo en la distancia', 2), ('La Incondicional', 2), ('Ahora te puedes marchar', 2), ('La Bikina', 3)],
  ),
  SingerRef(
    name: 'Alejandro Sanz',
    family: VoiceType.tenor,
    typeLabel: 'Tenor (estimado)',
    certainty: Certainty.estimada,
    tessLow: 50,
    tessHigh: 70,
    weight: 1,
    genres: ['Pop', 'Balada'],
    style: 'Fraseo con aire flamenco, adornos y una textura rasgada característica.',
    registers: ['Pecho', 'Voz mixta'],
    techniques: ['ornamentos', 'fraseo', 'melisma', 'raspada'],
    songs: [('Amiga mía', 2), ('Y si fuera ella', 2), ('Corazón partío', 2)],
  ),
  SingerRef(
    name: 'Abel Pintos',
    family: VoiceType.tenor,
    typeLabel: 'Tenor (estimado)',
    certainty: Certainty.estimada,
    tessLow: 50,
    tessHigh: 71,
    weight: 1,
    genres: ['Folklore', 'Pop', 'Balada'],
    style: 'Voz clara y cálida, legato, buen uso de la voz de cabeza y dinámicas suaves.',
    registers: ['Pecho', 'Voz de cabeza'],
    techniques: ['legato', 'fraseo', 'vibrato', 'cabeza', 'dinamicas'],
    songs: [('Oncemil', 1), ('Aquí te espero', 2), ('Sin principio ni final', 2), ('La llave', 2)],
  ),
  SingerRef(
    name: 'Luciano Pereyra',
    family: VoiceType.tenor,
    typeLabel: 'Tenor lírico (estimado)',
    certainty: Certainty.estimada,
    tessLow: 51,
    tessHigh: 74,
    weight: 1,
    genres: ['Folklore', 'Balada', 'Pop'],
    style: 'Agudos potentes y sostenidos, vibrato amplio y mucha intensidad romántica.',
    registers: ['Pecho', 'Voz mixta'],
    techniques: ['belting', 'vibrato', 'dinamicas', 'legato', 'mixta'],
    songs: [('Como tú', 2), ('Tu mano', 2), ('Si te vas', 2)],
  ),
  SingerRef(
    name: 'Andrea Bocelli',
    family: VoiceType.tenor,
    typeLabel: 'Tenor lírico',
    certainty: Certainty.documentada,
    tessLow: 50,
    tessHigh: 72,
    weight: 1,
    genres: ['Clásico', 'Balada'],
    style: 'Canto lírico: legato, resonancia amplia y vibrato clásico.',
    registers: ['Voz mixta', 'Cobertura lírica'],
    techniques: ['legato', 'vibrato', 'resonancia', 'dinamicas'],
    songs: [('Vivo per lei', 2), ('Con te partirò', 3)],
  ),
  SingerRef(
    name: 'Frank Sinatra',
    family: VoiceType.baritono,
    typeLabel: 'Barítono (estimado)',
    certainty: Certainty.estimada,
    tessLow: 43,
    tessHigh: 63,
    weight: 1,
    genres: ['Jazz', 'Balada'],
    style: 'Fraseo conversado, respiración larga y legato natural.',
    registers: ['Pecho'],
    techniques: ['fraseo', 'legato', 'respiracion', 'dinamicas'],
    songs: [('Fly Me to the Moon', 1), ('Strangers in the Night', 2), ('My Way', 2)],
  ),
  SingerRef(
    name: 'Elvis Presley',
    family: VoiceType.baritono,
    typeLabel: 'Barítono (estimado)',
    certainty: Certainty.estimada,
    tessLow: 43,
    tessHigh: 65,
    weight: 1,
    genres: ['Rock', 'Gospel', 'Balada'],
    style: 'Graves cálidos, vibrato expresivo y fraseo con mucha personalidad.',
    registers: ['Pecho', 'Voz mixta'],
    techniques: ['pecho', 'vibrato', 'fraseo', 'dinamicas'],
    songs: [("Can't Help Falling in Love", 1), ('Love Me Tender', 1), ('Suspicious Minds', 2)],
  ),
  SingerRef(
    name: 'Josh Groban',
    family: VoiceType.baritono,
    typeLabel: 'Barítono lírico (estimado)',
    certainty: Certainty.estimada,
    tessLow: 45,
    tessHigh: 67,
    weight: 1,
    genres: ['Clásico', 'Pop', 'Balada'],
    style: 'Pop clásico con resonancia redonda, legato y agudos cubiertos.',
    registers: ['Pecho', 'Voz mixta'],
    techniques: ['legato', 'vibrato', 'resonancia', 'dinamicas'],
    songs: [('To Where You Are', 2), ('You Raise Me Up', 2)],
  ),
  SingerRef(
    name: 'Johnny Cash',
    family: VoiceType.bajo,
    altFamily: VoiceType.baritono,
    typeLabel: 'Bajo-barítono (estimado)',
    certainty: Certainty.estimada,
    tessLow: 38,
    tessHigh: 58,
    weight: 2,
    genres: ['Country', 'Rock'],
    style: 'Voz grave y firme, fraseo hablado y resonancia de pecho.',
    registers: ['Pecho grave'],
    techniques: ['pecho', 'fraseo', 'resonancia'],
    songs: [('I Walk the Line', 1), ('Ring of Fire', 1), ('Hurt', 1)],
  ),
  SingerRef(
    name: 'Barry White',
    family: VoiceType.bajo,
    typeLabel: 'Bajo',
    certainty: Certainty.documentada,
    tessLow: 36,
    tessHigh: 55,
    weight: 2,
    genres: ['Soul', 'R&B'],
    style: 'Graves profundos y aterciopelados, resonancia de pecho y legato.',
    registers: ['Pecho grave'],
    techniques: ['pecho', 'resonancia', 'legato', 'fraseo'],
    songs: [("Can't Get Enough of Your Love, Babe", 2), ("You're the First, the Last, My Everything", 2)],
  ),
  SingerRef(
    name: 'Leonard Cohen',
    family: VoiceType.bajo,
    altFamily: VoiceType.baritono,
    typeLabel: 'Bajo-barítono (estimado)',
    certainty: Certainty.estimada,
    tessLow: 36,
    tessHigh: 55,
    weight: 1,
    genres: ['Country', 'Balada'],
    style: 'Voz grave casi hablada; todo está en el fraseo y la intención.',
    registers: ['Pecho grave'],
    techniques: ['fraseo', 'resonancia', 'pecho'],
    songs: [('Hallelujah', 1), ('Suzanne', 1)],
  ),
  SingerRef(
    name: 'Adele',
    family: VoiceType.mezzosoprano,
    typeLabel: 'Mezzosoprano (estimado)',
    certainty: Certainty.estimada,
    tessLow: 53,
    tessHigh: 74,
    weight: 2,
    genres: ['Pop', 'Soul', 'Balada'],
    style: 'Voz de pecho potente, belting emotivo y dinámicas muy marcadas.',
    registers: ['Pecho', 'Voz mixta'],
    techniques: ['pecho', 'belting', 'mixta', 'dinamicas', 'fraseo'],
    songs: [('Make You Feel My Love', 1), ('Someone Like You', 2), ('Hello', 3), ('Rolling in the Deep', 3)],
  ),
  SingerRef(
    name: 'Beyoncé',
    family: VoiceType.mezzosoprano,
    typeLabel: 'Mezzosoprano lírica (estimado)',
    certainty: Certainty.estimada,
    tessLow: 55,
    tessHigh: 77,
    weight: 1,
    genres: ['R&B', 'Pop', 'Soul'],
    style: 'Runs y melismas complejos, belting y gran control de la intensidad.',
    registers: ['Pecho', 'Voz mixta', 'Voz de cabeza'],
    techniques: ['runs', 'melisma', 'belting', 'agilidad', 'dinamicas'],
    songs: [('If I Were a Boy', 2), ('Halo', 3), ('Listen', 3), ('Love On Top', 3)],
  ),
  SingerRef(
    name: 'Whitney Houston',
    family: VoiceType.mezzosoprano,
    typeLabel: 'Mezzosoprano (estimado)',
    certainty: Certainty.estimada,
    tessLow: 55,
    tessHigh: 77,
    weight: 2,
    genres: ['Pop', 'Soul', 'Gospel', 'R&B'],
    style: 'Gospel y pop: belting brillante, melismas, vibrato y dinámicas enormes.',
    registers: ['Pecho', 'Voz mixta'],
    techniques: ['belting', 'melisma', 'runs', 'dinamicas', 'vibrato', 'mixta'],
    songs: [('Greatest Love of All', 2), ('I Have Nothing', 3), ('I Will Always Love You', 3)],
  ),
  SingerRef(
    name: 'Christina Aguilera',
    family: VoiceType.mezzosoprano,
    altFamily: VoiceType.soprano,
    typeLabel: 'Mezzosoprano / soprano',
    certainty: Certainty.discutida,
    certaintyNote: 'Se la clasifica tanto como mezzosoprano como soprano.',
    tessLow: 57,
    tessHigh: 79,
    weight: 2,
    genres: ['Pop', 'Soul', 'R&B'],
    style: 'Runs muy rápidos, ornamentaciones, belting potente y algo de textura.',
    registers: ['Pecho', 'Voz mixta', 'Voz de cabeza'],
    techniques: ['runs', 'melisma', 'belting', 'ornamentos', 'agilidad'],
    songs: [('Say Something', 2), ('Beautiful', 2), ('Hurt', 3)],
  ),
  SingerRef(
    name: 'Ariana Grande',
    family: VoiceType.soprano,
    typeLabel: 'Soprano ligera (estimado)',
    certainty: Certainty.estimada,
    tessLow: 62,
    tessHigh: 81,
    weight: 0,
    genres: ['Pop', 'R&B'],
    style: 'Melismas rápidos, voz de cabeza liviana, adornos y agudos muy altos.',
    registers: ['Voz mixta', 'Voz de cabeza'],
    techniques: ['melisma', 'runs', 'cabeza', 'ornamentos', 'agilidad', 'transiciones'],
    songs: [('Thank U, Next', 1), ('Moonlight', 2), ('Into You', 2), ('Dangerous Woman', 3)],
  ),
  SingerRef(
    name: 'Sarah Brightman',
    family: VoiceType.soprano,
    typeLabel: 'Soprano (estimado)',
    certainty: Certainty.estimada,
    tessLow: 62,
    tessHigh: 84,
    weight: 0,
    genres: ['Clásico', 'Pop'],
    style: 'Soprano de crossover: voz de cabeza luminosa, legato y vibrato clásico.',
    registers: ['Voz de cabeza'],
    techniques: ['cabeza', 'legato', 'vibrato', 'resonancia'],
    songs: [('Scarborough Fair', 2), ('Time to Say Goodbye', 3)],
  ),
  SingerRef(
    name: 'Mercedes Sosa',
    family: VoiceType.contralto,
    typeLabel: 'Contralto',
    certainty: Certainty.documentada,
    tessLow: 50,
    tessHigh: 70,
    weight: 2,
    genres: ['Folklore'],
    style: 'Voz grave y profunda, legato, resonancia amplia y una interpretación muy sentida.',
    registers: ['Pecho'],
    techniques: ['pecho', 'legato', 'resonancia', 'fraseo', 'dinamicas'],
    songs: [('Gracias a la vida', 1), ('Todo cambia', 1), ('Alfonsina y el mar', 2)],
  ),
  SingerRef(
    name: 'Tracy Chapman',
    family: VoiceType.contralto,
    typeLabel: 'Contralto (estimado)',
    certainty: Certainty.estimada,
    tessLow: 50,
    tessHigh: 69,
    weight: 1,
    genres: ['Country', 'Pop'],
    style: 'Voz grave y cálida, fraseo íntimo y sin adornos.',
    registers: ['Pecho'],
    techniques: ['pecho', 'fraseo', 'legato'],
    songs: [('Fast Car', 1), ('Baby Can I Hold You', 1)],
  ),
  SingerRef(
    name: 'Toni Braxton',
    family: VoiceType.contralto,
    typeLabel: 'Contralto (estimado)',
    certainty: Certainty.estimada,
    tessLow: 48,
    tessHigh: 70,
    weight: 2,
    genres: ['R&B', 'Pop', 'Soul'],
    style: 'Graves aterciopelados, resonancia oscura y runs suaves de R&B.',
    registers: ['Pecho grave', 'Voz mixta'],
    techniques: ['pecho', 'resonancia', 'runs', 'fraseo'],
    songs: [('Another Sad Love Song', 2), ('Un-Break My Heart', 2)],
  ),
  SingerRef(
    name: 'Amy Winehouse',
    family: VoiceType.contralto,
    typeLabel: 'Contralto (estimado)',
    certainty: Certainty.estimada,
    tessLow: 52,
    tessHigh: 72,
    weight: 2,
    genres: ['Jazz', 'Soul'],
    style: 'Fraseo de jazz, adornos, colocación de pecho y mucha personalidad.',
    registers: ['Pecho', 'Voz mixta'],
    techniques: ['fraseo', 'ornamentos', 'pecho', 'dinamicas'],
    songs: [('Valerie', 2), ('Back to Black', 2), ('Rehab', 2)],
  ),
];

const _male = [VoiceType.bajo, VoiceType.baritono, VoiceType.tenor];
const _female = [VoiceType.contralto, VoiceType.mezzosoprano, VoiceType.soprano];

/// Una recomendacion: el cantante, cuanto coincide y por que.
class SingerMatch {
  const SingerMatch(this.singer, this.score, this.reasons);
  final SingerRef singer;
  final double score;
  final List<String> reasons;
}

int _weightOf(String subtype) {
  final s = subtype.toLowerCase();
  if (s.contains('liger') || s.contains('leggiero') || s.contains('soubrette') || s.contains('coloratura')) return 0;
  if (s.contains('dram') || s.contains('spinto') || s.contains('heroic') || s.contains('profundo')) return 2;
  return 1;
}

const _weightNames = ['ligera', 'lírica', 'con cuerpo'];

/// Entre 5 y 10 cantantes que comparten caracteristicas con tu voz.
/// Sin perfil, se recomienda solo por los generos que elegiste.
List<SingerMatch> similarSingers(StoredVoiceProfile? profile, Set<String> genres) {
  final out = <SingerMatch>[];
  for (final s in singers) {
    var score = 0.0;
    final why = <String>[];
    if (profile != null) {
      final f = profile.family;
      final sameSide = (_male.contains(f) && _male.contains(s.family)) || (_female.contains(f) && _female.contains(s.family));
      if (s.family == f) {
        score += 5;
        why.add(s.certainty == Certainty.discutida ? 'Una de sus clasificaciones posibles es la tuya' : 'Mismo tipo de voz que el tuyo');
      } else if (s.altFamily == f) {
        score += 3.5;
        why.add('Su clasificación se discute y una opción es tu tipo de voz');
      } else if (sameSide) {
        final d = ((_male.contains(f) ? _male : _female).indexOf(f) - (_male.contains(f) ? _male : _female).indexOf(s.family)).abs();
        if (d == 1) {
          score += 1.5;
          why.add('Tipo de voz vecino al tuyo');
        }
      }
      final lo = profile.tessituraLow, hi = profile.tessituraHigh;
      if (lo != null && hi != null && sameSide) {
        final overlap = (hi < s.tessHigh ? hi : s.tessHigh) - (lo > s.tessLow ? lo : s.tessLow);
        if (overlap >= 5) {
          score += (overlap / 12) * 3;
          why.add('Su zona cómoda coincide con la tuya en $overlap semitonos');
        }
      }
      if (sameSide && _weightOf(profile.subtype) == s.weight) {
        score += 1.5;
        why.add('Voz de peso parecido (${_weightNames[s.weight]})');
      }
    }
    final g = s.genres.where(genres.contains).toList();
    if (g.isNotEmpty) {
      score += 1.5 * g.length;
      why.add('Canta ${g.join(', ')}, que te gusta');
    }
    if (score > 0) out.add(SingerMatch(s, score, why));
  }
  out.sort((a, b) => b.score.compareTo(a.score));
  // Variedad: no mas de 4 de un mismo genero principal entre los primeros.
  final picked = <SingerMatch>[];
  final perGenre = <String, int>{};
  for (final m in out) {
    final g = m.singer.genres.first;
    if ((perGenre[g] ?? 0) >= 4 && out.length > 10) continue;
    perGenre[g] = (perGenre[g] ?? 0) + 1;
    picked.add(m);
    if (picked.length == 10) break;
  }
  return picked;
}

/// Rutina para aprender el estilo de uno o varios cantantes: tecnicas
/// ordenadas por cuantos las comparten, entre calentamiento y enfriamiento.
List<String> styleTechniques(List<SingerRef> chosen, {int max = 5}) {
  final count = <String, int>{};
  for (final s in chosen) {
    for (var i = 0; i < s.techniques.length; i++) {
      // Las primeras de cada cantante pesan mas.
      count[s.techniques[i]] = (count[s.techniques[i]] ?? 0) + (10 - i);
    }
  }
  final ordered = count.keys.toList()..sort((a, b) => count[b]!.compareTo(count[a]!));
  return ['calentamiento', ...ordered.where((t) => t != 'calentamiento').take(max)];
}

/// Generos preferidos del usuario.
class GenrePrefs {
  static const _key = 'fav_genres_v1';
  static Future<Set<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return {};
      return {for (final g in jsonDecode(raw) as List) g as String};
    } catch (_) {
      return {};
    }
  }

  static Future<void> save(Set<String> g) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(g.toList()));
    } catch (_) {}
  }
}

String certaintyLabel(Certainty c) => switch (c) {
  Certainty.documentada => 'Clasificación documentada',
  Certainty.estimada => 'Estimada a partir de grabaciones',
  Certainty.discutida => 'Clasificación discutida',
};
