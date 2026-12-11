import 'package:core_models/core_models.dart';

import '../l10n/l10n.dart';

/// Los 7 tipos de voz del repertorio (el contratenor es un subtipo en el
/// resto de la app; aca tiene su propia lista).
enum SongVoice { bajo, baritono, tenor, contratenor, contralto, mezzosoprano, soprano }

/// Tema recomendado: solo datos (sin letra ni audio). Tono y rango de la
/// melodia son aproximados, de la version mas conocida. MIDI con Do4 = 60.
class RecommendedSong {
  const RecommendedSong(
    this.title,
    this.artist,
    this.keyRoot,
    this.minor,
    this.lowMidi,
    this.highMidi,
    this.difficulty,
    this.genre,
  );

  final String title;
  final String artist;

  /// Tonica del tono original: 0 = Do ... 11 = Si.
  final int keyRoot;
  final bool minor;
  final int lowMidi;
  final int highMidi;

  /// 1 facil, 2 intermedia, 3 dificil.
  final int difficulty;

  /// Genero en espanol (se traduce con t()).
  final String genre;
}

/// Como queda un tema en tu voz: [total] semitonos de transporte, partidos
/// en un cambio de tono ([keyShift]) y octavas ([octaves]) para cantarlo
/// una octava arriba/abajo de la version original.
class SongFit {
  const SongFit(this.song, this.total, this.userLow, this.userHigh);

  final RecommendedSong song;
  final int total;
  final int userLow;
  final int userHigh;

  int get keyShift => SongRecommender.splitShift(total).$1;
  int get octaves => SongRecommender.splitShift(total).$2;
  int get newKeyRoot => (song.keyRoot + keyShift) % 12;
  int get low => song.lowMidi + total;
  int get high => song.highMidi + total;

  /// Semitonos que la melodia excede a tu tesitura (0 = entra entera).
  int get excess => ((song.highMidi - song.lowMidi) - (userHigh - userLow)).clamp(0, 48);
}

class SongRecommender {
  static const _solfege = ['Do', 'Do#', 'Re', 'Re#', 'Mi', 'Fa', 'Fa#', 'Sol', 'Sol#', 'La', 'La#', 'Si'];
  static const _majorKeys = ['Do', 'Reb', 'Re', 'Mib', 'Mi', 'Fa', 'Fa#', 'Sol', 'Lab', 'La', 'Sib', 'Si'];
  static const _minorKeys = ['Do', 'Do#', 'Re', 'Mib', 'Mi', 'Fa', 'Fa#', 'Sol', 'Sol#', 'La', 'Sib', 'Si'];

  /// Tesitura tipica (zona comoda, no la extension) de cada voz.
  static const tessitura = <SongVoice, (int, int)>{
    SongVoice.bajo: (41, 60),
    SongVoice.baritono: (45, 64),
    SongVoice.tenor: (48, 67),
    SongVoice.contratenor: (55, 74),
    SongVoice.contralto: (53, 72),
    SongVoice.mezzosoprano: (57, 76),
    SongVoice.soprano: (60, 79),
  };

  static String voiceLabel(SongVoice voice) => switch (voice) {
    SongVoice.bajo => t('Bajo'),
    SongVoice.baritono => t('Barítono'),
    SongVoice.tenor => t('Tenor'),
    SongVoice.contratenor => t('Contratenor'),
    SongVoice.contralto => t('Contralto'),
    SongVoice.mezzosoprano => t('Mezzosoprano'),
    SongVoice.soprano => t('Soprano'),
  };

  /// Tipo de voz del repertorio a partir de la clasificacion guardada.
  static SongVoice voiceFor(VoiceType family, [String? subtype]) {
    final s = (subtype ?? '').toLowerCase();
    if (s.contains('contratenor') || s.contains('sopranista')) return SongVoice.contratenor;
    return switch (family) {
      VoiceType.bajo => SongVoice.bajo,
      VoiceType.baritono => SongVoice.baritono,
      VoiceType.tenor => SongVoice.tenor,
      VoiceType.contralto => SongVoice.contralto,
      VoiceType.mezzosoprano => SongVoice.mezzosoprano,
      VoiceType.soprano => SongVoice.soprano,
    };
  }

  /// Nota con octava en la notacion de la app (60 = Do4).
  static String noteName(int midi) => '${_solfege[midi % 12]}${midi ~/ 12 - 1}';

  static String keyName(int root, bool minor) =>
      t(minor ? '{nota} menor' : '{nota} mayor', {'nota': (minor ? _minorKeys : _majorKeys)[root % 12]});

  /// Semitonos para llevar la melodia [songLow]-[songHigh] a la tesitura
  /// [userLow]-[userHigh]: el menor movimiento que la hace entrar; si la
  /// melodia es mas amplia que la tesitura, la centra.
  static int bestShift(int songLow, int songHigh, int userLow, int userHigh) {
    if (songHigh - songLow >= userHigh - userLow) {
      return (((userLow + userHigh) - (songLow + songHigh)) / 2).round();
    }
    if (songLow < userLow) return userLow - songLow;
    if (songHigh > userHigh) return userHigh - songHigh;
    return 0;
  }

  /// Parte [total] en (cambio de tono, octavas). Hasta 7 semitonos se
  /// transporta tal cual; mas que eso conviene cambiar de octava.
  static (int, int) splitShift(int total) {
    if (total.abs() <= 7) return (total, 0);
    var key = total % 12;
    if (key > 6) key -= 12;
    return (key, (total - key) ~/ 12);
  }

  static SongFit fit(RecommendedSong song, int userLow, int userHigh) =>
      SongFit(song, bestShift(song.lowMidi, song.highMidi, userLow, userHigh), userLow, userHigh);

  static List<RecommendedSong> songsFor(SongVoice voice) => _songs[voice]!;

  static const _songs = <SongVoice, List<RecommendedSong>>{
    SongVoice.bajo: [
      RecommendedSong('Ring of Fire', 'Johnny Cash', 7, false, 43, 59, 1, 'Country'),
      RecommendedSong('Hurt', 'Johnny Cash', 9, true, 45, 60, 1, 'Rock'),
      RecommendedSong('Folsom Prison Blues', 'Johnny Cash', 4, false, 47, 59, 1, 'Country'),
      RecommendedSong('Hallelujah', 'Leonard Cohen', 0, false, 43, 57, 1, 'Folk'),
      RecommendedSong('Sixteen Tons', 'Tennessee Ernie Ford', 2, true, 45, 60, 1, 'Country'),
      RecommendedSong('Amazing Grace', 'Tradicional', 7, false, 43, 55, 1, 'Folk'),
      RecommendedSong('Your Man', 'Josh Turner', 10, false, 41, 62, 2, 'Country'),
      RecommendedSong("Ol' Man River", 'Paul Robeson', 3, false, 41, 62, 3, 'Musical'),
      RecommendedSong('Los ejes de mi carreta', 'Atahualpa Yupanqui', 9, true, 45, 59, 1, 'Folklore'),
      RecommendedSong('Duerme negrito', 'Atahualpa Yupanqui', 4, true, 45, 57, 1, 'Folklore'),
      RecommendedSong('No soy de aquí ni soy de allá', 'Facundo Cabral', 2, false, 45, 59, 1, 'Folk'),
      RecommendedSong('Bésame mucho', 'Consuelo Velázquez', 2, true, 45, 62, 2, 'Bolero'),
      RecommendedSong('Cuando un amigo se va', 'Alberto Cortez', 9, true, 45, 60, 2, 'Balada'),
    ],
    SongVoice.baritono: [
      RecommendedSong("Can't Help Falling in Love", 'Elvis Presley', 2, false, 45, 62, 1, 'Balada'),
      RecommendedSong("Ain't No Sunshine", 'Bill Withers', 9, true, 52, 64, 1, 'Soul / R&B'),
      RecommendedSong('Stand by Me', 'Ben E. King', 9, false, 52, 66, 1, 'Soul / R&B'),
      RecommendedSong('Imagine', 'John Lennon', 0, false, 48, 62, 1, 'Pop'),
      RecommendedSong('Wonderful Tonight', 'Eric Clapton', 7, false, 50, 62, 1, 'Balada'),
      RecommendedSong("Knockin' on Heaven's Door", 'Bob Dylan', 7, false, 50, 62, 1, 'Rock'),
      RecommendedSong('Hey There Delilah', "Plain White T's", 2, false, 50, 66, 1, 'Pop'),
      RecommendedSong('My Way', 'Frank Sinatra', 2, false, 50, 66, 2, 'Jazz'),
      RecommendedSong('Wicked Game', 'Chris Isaak', 11, true, 47, 69, 2, 'Rock'),
      RecommendedSong('The Sound of Silence', 'Disturbed', 6, true, 42, 66, 3, 'Rock'),
      RecommendedSong('Tennessee Whiskey', 'Chris Stapleton', 9, false, 45, 69, 3, 'Country'),
      RecommendedSong('Volver', 'Carlos Gardel', 2, true, 47, 62, 2, 'Tango'),
      RecommendedSong('Te recuerdo Amanda', 'Víctor Jara', 4, true, 48, 62, 1, 'Folk'),
      RecommendedSong('Lamento boliviano', 'Enanitos Verdes', 4, true, 50, 66, 2, 'Rock'),
      RecommendedSong('Persiana americana', 'Soda Stereo', 4, true, 50, 66, 2, 'Rock'),
      RecommendedSong('La flaca', 'Jarabe de Palo', 2, false, 50, 64, 1, 'Pop'),
    ],
    SongVoice.tenor: [
      RecommendedSong('Yesterday', 'The Beatles', 5, false, 52, 65, 1, 'Pop'),
      RecommendedSong('Let It Be', 'The Beatles', 0, false, 52, 65, 1, 'Pop'),
      RecommendedSong('Have You Ever Seen the Rain', 'Creedence Clearwater Revival', 0, false, 52, 67, 1, 'Rock'),
      RecommendedSong('La Bamba', 'Ritchie Valens', 0, false, 55, 67, 1, 'Latino'),
      RecommendedSong('Ojalá que llueva café', 'Juan Luis Guerra', 7, false, 52, 67, 1, 'Latino'),
      RecommendedSong('Perfect', 'Ed Sheeran', 8, false, 51, 68, 2, 'Pop'),
      RecommendedSong('Thinking Out Loud', 'Ed Sheeran', 2, false, 50, 69, 2, 'Pop'),
      RecommendedSong('Just the Way You Are', 'Bruno Mars', 5, false, 53, 70, 2, 'Pop'),
      RecommendedSong('Creep', 'Radiohead', 7, false, 55, 71, 2, 'Rock'),
      RecommendedSong('Yellow', 'Coldplay', 11, false, 54, 71, 2, 'Rock'),
      RecommendedSong('Hotel California', 'Eagles', 11, true, 50, 69, 2, 'Rock'),
      RecommendedSong('Despacito', 'Luis Fonsi', 11, true, 54, 69, 2, 'Latino'),
      RecommendedSong('Bohemian Rhapsody', 'Queen', 10, false, 46, 70, 3, 'Rock'),
      RecommendedSong("Livin' on a Prayer", 'Bon Jovi', 4, true, 52, 71, 3, 'Rock'),
      RecommendedSong('Hallelujah', 'Jeff Buckley', 0, false, 52, 72, 3, 'Balada'),
      RecommendedSong('Libre', 'Nino Bravo', 2, false, 50, 71, 3, 'Balada'),
    ],
    SongVoice.contratenor: [
      RecommendedSong('Scarborough Fair', 'Tradicional', 4, true, 57, 71, 1, 'Folk'),
      RecommendedSong('Ombra mai fù', 'G. F. Händel', 5, false, 60, 77, 2, 'Clásica'),
      RecommendedSong("Lascia ch'io pianga", 'G. F. Händel', 5, false, 65, 79, 2, 'Clásica'),
      RecommendedSong('Pie Jesu', 'Gabriel Fauré', 10, false, 63, 77, 2, 'Clásica'),
      RecommendedSong('Ave Maria', 'Franz Schubert', 10, false, 65, 77, 2, 'Clásica'),
      RecommendedSong('Stay With Me', 'Sam Smith', 0, false, 55, 72, 2, 'Soul / R&B'),
      RecommendedSong("Stayin' Alive", 'Bee Gees', 5, true, 58, 75, 2, 'Pop'),
      RecommendedSong('How Deep Is Your Love', 'Bee Gees', 3, false, 55, 72, 2, 'Pop'),
      RecommendedSong('Hijo de la luna', 'Mecano', 2, true, 60, 74, 2, 'Pop'),
      RecommendedSong('Cucurrucucú paloma', 'Caetano Veloso', 9, false, 57, 74, 2, 'Latino'),
      RecommendedSong("Dido's Lament", 'Henry Purcell', 7, true, 62, 79, 3, 'Clásica'),
      RecommendedSong('Take On Me', 'a-ha', 9, false, 52, 76, 3, 'Pop'),
      RecommendedSong('Kiss', 'Prince', 9, false, 60, 79, 3, 'Soul / R&B'),
    ],
    SongVoice.contralto: [
      RecommendedSong('Make You Feel My Love', 'Adele', 10, false, 53, 70, 1, 'Balada'),
      RecommendedSong('Fast Car', 'Tracy Chapman', 2, false, 53, 67, 1, 'Folk'),
      RecommendedSong('Royals', 'Lorde', 2, false, 55, 72, 1, 'Pop'),
      RecommendedSong('Gracias a la vida', 'Mercedes Sosa', 9, true, 52, 69, 1, 'Folklore'),
      RecommendedSong('Valerie', 'Amy Winehouse', 3, false, 55, 72, 2, 'Soul / R&B'),
      RecommendedSong('Back to Black', 'Amy Winehouse', 2, true, 53, 69, 2, 'Soul / R&B'),
      RecommendedSong('Rehab', 'Amy Winehouse', 0, false, 55, 72, 2, 'Soul / R&B'),
      RecommendedSong('Feeling Good', 'Nina Simone', 7, true, 50, 69, 2, 'Jazz'),
      RecommendedSong('Summertime', 'Ella Fitzgerald', 9, true, 53, 69, 2, 'Jazz'),
      RecommendedSong('Alfonsina y el mar', 'Mercedes Sosa', 0, true, 53, 70, 2, 'Folklore'),
      RecommendedSong('La Llorona', 'Chavela Vargas', 9, true, 53, 70, 2, 'Folklore'),
      RecommendedSong('Piensa en mí', 'Luz Casal', 7, true, 53, 69, 2, 'Bolero'),
      RecommendedSong('Hello', 'Adele', 5, true, 53, 75, 3, 'Balada'),
      RecommendedSong('Rolling in the Deep', 'Adele', 0, true, 55, 75, 3, 'Pop'),
    ],
    SongVoice.mezzosoprano: [
      RecommendedSong('Jolene', 'Dolly Parton', 1, true, 61, 73, 1, 'Country'),
      RecommendedSong('Mamma Mia', 'ABBA', 2, false, 62, 74, 1, 'Pop'),
      RecommendedSong('Rosas', 'La Oreja de Van Gogh', 9, false, 60, 74, 1, 'Pop'),
      RecommendedSong('Como la flor', 'Selena', 0, false, 57, 72, 1, 'Latino'),
      RecommendedSong('Dancing Queen', 'ABBA', 9, false, 61, 76, 2, 'Pop'),
      RecommendedSong('Zombie', 'The Cranberries', 4, true, 59, 74, 2, 'Rock'),
      RecommendedSong('Respect', 'Aretha Franklin', 0, false, 55, 76, 2, 'Soul / R&B'),
      RecommendedSong('Someone Like You', 'Adele', 9, false, 57, 76, 2, 'Balada'),
      RecommendedSong('Me muero', 'La 5ª Estación', 7, false, 57, 74, 2, 'Pop'),
      RecommendedSong('Tu falta de querer', 'Mon Laferte', 9, true, 55, 74, 2, 'Bolero'),
      RecommendedSong('Habanera (Carmen)', 'Georges Bizet', 2, true, 62, 77, 2, 'Clásica'),
      RecommendedSong('Shallow', 'Lady Gaga', 7, false, 55, 79, 3, 'Balada'),
      RecommendedSong('Let It Go', 'Idina Menzel', 8, false, 53, 75, 3, 'Musical'),
      RecommendedSong('Amor eterno', 'Rocío Dúrcal', 0, false, 57, 76, 3, 'Balada'),
    ],
    SongVoice.soprano: [
      RecommendedSong('Me voy', 'Julieta Venegas', 0, false, 60, 74, 1, 'Pop'),
      RecommendedSong('Hasta la raíz', 'Natalia Lafourcade', 5, false, 57, 74, 1, 'Latino'),
      RecommendedSong('Cielito lindo', 'Tradicional', 2, false, 60, 77, 2, 'Folklore'),
      RecommendedSong('Somewhere Over the Rainbow', 'Judy Garland', 8, false, 63, 77, 2, 'Musical'),
      RecommendedSong('Part of Your World', 'Jodi Benson', 5, false, 60, 76, 2, 'Musical'),
      RecommendedSong('Ave Maria', 'Franz Schubert', 10, false, 65, 77, 2, 'Clásica'),
      RecommendedSong("Lascia ch'io pianga", 'G. F. Händel', 5, false, 65, 79, 2, 'Clásica'),
      RecommendedSong('Hero', 'Mariah Carey', 4, false, 56, 78, 2, 'Balada'),
      RecommendedSong('Memory', 'Elaine Paige', 10, false, 58, 77, 3, 'Musical'),
      RecommendedSong('O mio babbino caro', 'Giacomo Puccini', 8, false, 63, 80, 3, 'Clásica'),
      RecommendedSong('My Heart Will Go On', 'Céline Dion', 4, false, 59, 78, 3, 'Balada'),
      RecommendedSong('Halo', 'Beyoncé', 9, false, 59, 78, 3, 'Pop'),
      RecommendedSong('I Will Always Love You', 'Whitney Houston', 9, false, 57, 80, 3, 'Balada'),
    ],
  };
}
