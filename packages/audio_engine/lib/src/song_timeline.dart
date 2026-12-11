/// Un fragmento de letra cantado sobre una nota, dentro de la linea de
/// tiempo de una cancion.
class SongNote {
  const SongNote({required this.text, required this.midiNote, required this.durationMs, this.startMs});

  final String text;
  final int midiNote;
  final int durationMs;

  /// Comienzo de la nota desde el principio de la cancion. Si falta, las
  /// notas van una detras de otra (sin silencios).
  final int? startMs;

  Map<String, dynamic> toJson() => {
    'text': text,
    'midi': midiNote,
    'duration_ms': durationMs,
    if (startMs != null) 'start_ms': startMs,
  };
}

/// Secuencia letra+melodia de una cancion, parseada del `lyrics_and_melody`
/// jsonb de la tabla `songs`:
/// {"notes": [{"text": "Ale", "midi": 60, "duration_ms": 500, "start_ms": 0}, ...]}
class SongTimeline {
  const SongTimeline(this.notes);

  final List<SongNote> notes;

  /// true si las notas traen su momento exacto (canciones reales, con
  /// silencios y el ritmo original).
  bool get isTimed => notes.isNotEmpty && notes.every((n) => n.startMs != null);

  factory SongTimeline.fromJson(Map<String, dynamic> json) {
    final notes = (json['notes'] as List).map((raw) {
      final map = Map<String, dynamic>.from(raw as Map);
      return SongNote(
        text: map['text'] as String,
        midiNote: map['midi'] as int,
        durationMs: map['duration_ms'] as int,
        startMs: map['start_ms'] as int?,
      );
    }).toList();
    return SongTimeline(notes);
  }
}
