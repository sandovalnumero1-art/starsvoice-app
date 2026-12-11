import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n.dart';
import 'karl_package.dart';

/// Canciones que viven en el celular: las de dominio publico que trae la
/// app y las que el usuario importa desde un MIDI / karaoke (.kar).
class LocalSongStore {
  static const _key = 'imported_songs_v1';

  /// Prefijo de id de las canciones locales (no se guardan intentos en el
  /// servidor: no existen alla).
  static const idPrefix = 'local-';

  static bool isLocal(Song song) => song.id.startsWith(idPrefix);
  static bool isImported(Song song) => song.id.startsWith('${idPrefix}user-');

  static Future<List<Song>> imported() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? const [];
    final songs = <Song>[];
    for (final item in raw) {
      try {
        songs.add(Song.fromJson(Map<String, dynamic>.from(jsonDecode(item) as Map)));
      } catch (_) {}
    }
    return songs;
  }

  static Future<Song> saveImported({
    required String title,
    required String artist,
    required List<SongNote> notes,
  }) async {
    final song = _song(
      id: '${idPrefix}user-${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      artist: artist,
      license: 'propia',
      difficulty: 3,
      notes: notes,
    );
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? <String>[];
    raw.add(jsonEncode(_toJson(song)));
    await prefs.setStringList(_key, raw);
    return song;
  }

  /// Cancion karaoke importada de un .karl (pista + letra, sin notas).
  static Future<Song> saveKaraoke({required String title, required KaraokeSong karaoke}) async {
    final song = Song.fromJson({
      'id': '${idPrefix}user-${DateTime.now().millisecondsSinceEpoch}',
      'title': title,
      'artist': 'Karaoke · pista',
      'difficulty': 3,
      'key_signature': '—',
      'lowest_note_midi': 48,
      'highest_note_midi': 72,
      'duration_seconds': karaoke.durationSec.ceil(),
      'license_type': 'propia',
      'lyrics_and_melody': {'karaoke': karaoke.toJson()},
      'created_at': DateTime.now().toIso8601String(),
    });
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? <String>[];
    raw.add(jsonEncode(_toJson(song)));
    await prefs.setStringList(_key, raw);
    return song;
  }

  static Future<void> delete(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? <String>[];
    for (final item in raw) {
      final json = jsonDecode(item) as Map;
      final audio = ((json['lyrics_and_melody'] as Map?)?['karaoke'] as Map?)?['audio'];
      if (json['id'] == id && audio is String) {
        try {
          await File(audio).delete();
        } catch (_) {}
      }
    }
    raw.removeWhere((item) => (jsonDecode(item) as Map)['id'] == id);
    await prefs.setStringList(_key, raw);
  }

  /// Canciones de dominio publico (melodias tradicionales, letras
  /// populares en castellano).
  static List<Song> bundled() => [
    _song(
      id: '${idPrefix}pd-estrellita',
      title: t('Estrellita'),
      artist: t('Tradicional'),
      license: 'dominio_publico',
      difficulty: 1,
      notes: _build([
        for (final phrase in [0, 1, 2, 2, 0, 1]) ..._estrellita[phrase],
      ]),
    ),
    _song(
      id: '${idPrefix}pd-cumpleanos',
      title: t('Cumpleaños feliz'),
      artist: t('Tradicional'),
      license: 'dominio_publico',
      difficulty: 2,
      notes: _build(_cumpleanos),
    ),
    _song(
      id: '${idPrefix}pd-martinillo',
      title: t('Martinillo'),
      artist: t('Tradicional'),
      license: 'dominio_publico',
      difficulty: 1,
      notes: _build(_martinillo),
    ),
  ];

  static Song _song({
    required String id,
    required String title,
    required String artist,
    required String license,
    required int difficulty,
    required List<SongNote> notes,
  }) {
    final midis = notes.map((n) => n.midiNote);
    final last = notes.last;
    return Song.fromJson({
      'id': id,
      'title': title,
      'artist': artist,
      'difficulty': difficulty,
      'key_signature': midiToNoteName(notes.first.midiNote),
      'lowest_note_midi': midis.reduce(math.min),
      'highest_note_midi': midis.reduce(math.max),
      'duration_seconds': (((last.startMs ?? 0) + last.durationMs) / 1000).ceil(),
      'license_type': license,
      'lyrics_and_melody': {
        'notes': [for (final n in notes) n.toJson()],
      },
      'created_at': DateTime(2026).toIso8601String(),
    });
  }

  static Map<String, dynamic> _toJson(Song song) => {
    'id': song.id,
    'title': song.title,
    'artist': song.artist,
    'difficulty': song.difficulty,
    'key_signature': song.keySignature,
    'lowest_note_midi': song.lowestNoteMidi,
    'highest_note_midi': song.highestNoteMidi,
    'duration_seconds': song.durationSeconds,
    'license_type': 'propia',
    'lyrics_and_melody': song.lyricsAndMelody,
    'created_at': song.createdAt.toIso8601String(),
  };

  /// (silaba, midi, duracion ms) seguidas -> notas con su comienzo.
  static List<SongNote> _build(List<(String, int, int)> items) {
    var t = 0;
    return [
      for (final (text, midi, ms) in items)
        SongNote(text: text, midiNote: midi, durationMs: ms, startMs: (t += ms) - ms),
    ];
  }
}

// Negra = 500 ms.
const _estrellita = [
  [
    ('Es', 60, 500),
    ('tre', 60, 500),
    ('lli', 67, 500),
    ('ta', 67, 500),
    ('dón', 69, 500),
    ('dees', 69, 500),
    ('tás', 67, 1000),
  ],
  [
    ('Me', 65, 500),
    ('pre', 65, 500),
    ('gun', 64, 500),
    ('to', 64, 500),
    ('qué', 62, 500),
    ('se', 62, 500),
    ('rás', 60, 1000),
  ],
  [
    ('En', 67, 500),
    ('el', 67, 500),
    ('cie', 65, 500),
    ('lo', 65, 500),
    ('yen', 64, 500),
    ('el', 64, 500),
    ('mar', 62, 1000),
  ],
];

const _cumpleanos = [
  ('Cum', 55, 375),
  ('ple', 55, 125),
  ('a', 57, 500),
  ('ños', 55, 500),
  ('fe', 60, 500),
  ('liz', 59, 1000),
  ('Cum', 55, 375),
  ('ple', 55, 125),
  ('a', 57, 500),
  ('ños', 55, 500),
  ('fe', 62, 500),
  ('liz', 60, 1000),
  ('te', 55, 375),
  ('de', 55, 125),
  ('se', 67, 500),
  ('a', 64, 500),
  ('mos', 60, 500),
  ('a', 59, 500),
  ('ti', 57, 1000),
  ('Cum', 65, 375),
  ('ple', 65, 125),
  ('a', 64, 500),
  ('ños', 60, 500),
  ('fe', 62, 500),
  ('liz', 60, 1500),
];

const _martinillo = [
  ('Mar', 65, 500),
  ('ti', 67, 500),
  ('ni', 69, 500),
  ('llo', 65, 500),
  ('Mar', 65, 500),
  ('ti', 67, 500),
  ('ni', 69, 500),
  ('llo', 65, 500),
  ('dón', 69, 500),
  ('dees', 70, 500),
  ('tás', 72, 1000),
  ('dón', 69, 500),
  ('dees', 70, 500),
  ('tás', 72, 1000),
  ('To', 72, 250),
  ('can', 74, 250),
  ('las', 72, 250),
  ('cam', 70, 250),
  ('pa', 69, 500),
  ('nas', 65, 500),
  ('To', 72, 250),
  ('can', 74, 250),
  ('las', 72, 250),
  ('cam', 70, 250),
  ('pa', 69, 500),
  ('nas', 65, 500),
  ('din', 65, 500),
  ('don', 60, 500),
  ('dan', 65, 1000),
  ('din', 65, 500),
  ('don', 60, 500),
  ('dan', 65, 1000),
];
