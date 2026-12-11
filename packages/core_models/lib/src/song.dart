enum LicenseType { propia, dominioPublico, licenciada, ejercicioInterno }

LicenseType _licenseFromString(String value) {
  const map = {
    'propia': LicenseType.propia,
    'dominio_publico': LicenseType.dominioPublico,
    'licenciada': LicenseType.licenciada,
    'ejercicio_interno': LicenseType.ejercicioInterno,
  };
  final license = map[value];
  if (license == null) throw ArgumentError('license_type desconocido: $value');
  return license;
}

class Song {
  const Song({
    required this.id,
    required this.title,
    required this.artist,
    required this.difficulty,
    required this.keySignature,
    required this.lowestNoteMidi,
    required this.highestNoteMidi,
    required this.durationSeconds,
    required this.licenseType,
    required this.createdAt,
    this.audioUrl,
    this.lyricsAndMelody,
  });

  factory Song.fromJson(Map<String, dynamic> json) {
    return Song(
      id: json['id'] as String,
      title: json['title'] as String,
      artist: json['artist'] as String,
      difficulty: json['difficulty'] as int,
      keySignature: json['key_signature'] as String,
      lowestNoteMidi: json['lowest_note_midi'] as int,
      highestNoteMidi: json['highest_note_midi'] as int,
      durationSeconds: json['duration_seconds'] as int,
      licenseType: _licenseFromString(json['license_type'] as String),
      audioUrl: json['audio_url'] as String?,
      lyricsAndMelody: json['lyrics_and_melody'] == null
          ? null
          : Map<String, dynamic>.from(json['lyrics_and_melody'] as Map),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  final String id;
  final String title;
  final String artist;
  final int difficulty;
  final String keySignature;
  final int lowestNoteMidi;
  final int highestNoteMidi;
  final int durationSeconds;
  final LicenseType licenseType;
  final String? audioUrl;
  final Map<String, dynamic>? lyricsAndMelody;
  final DateTime createdAt;
}

class SongAttempt {
  const SongAttempt({
    required this.id,
    required this.userId,
    required this.songId,
    required this.pitchAccuracy,
    required this.overallScore,
    required this.completedAt,
    required this.durationSeconds,
    this.rhythmAccuracy,
    this.stability,
    this.melodicPrecision,
  });

  factory SongAttempt.fromJson(Map<String, dynamic> json) {
    return SongAttempt(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      songId: json['song_id'] as String,
      pitchAccuracy: (json['pitch_accuracy'] as num).toDouble(),
      rhythmAccuracy: (json['rhythm_accuracy'] as num?)?.toDouble(),
      stability: (json['stability'] as num?)?.toDouble(),
      melodicPrecision: (json['melodic_precision'] as num?)?.toDouble(),
      overallScore: (json['overall_score'] as num).toDouble(),
      completedAt: DateTime.parse(json['completed_at'] as String),
      durationSeconds: json['duration_seconds'] as int,
    );
  }

  final String id;
  final String userId;
  final String songId;
  final double pitchAccuracy;
  final double? rhythmAccuracy;
  final double? stability;
  final double? melodicPrecision;
  final double overallScore;
  final DateTime completedAt;
  final int durationSeconds;
}
