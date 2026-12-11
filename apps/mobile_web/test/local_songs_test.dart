import 'package:audio_engine/audio_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/local_song_store.dart';

void main() {
  test('las canciones libres traen melodia con ritmo y letra', () {
    final songs = LocalSongStore.bundled();
    expect(songs.map((s) => s.title), ['Estrellita', 'Cumpleaños feliz', 'Martinillo']);
    for (final song in songs) {
      final timeline = SongTimeline.fromJson(song.lyricsAndMelody!);
      expect(timeline.isTimed, isTrue);
      expect(timeline.notes.length, greaterThan(20));
      for (var i = 1; i < timeline.notes.length; i++) {
        final prev = timeline.notes[i - 1];
        expect(timeline.notes[i].startMs, prev.startMs! + prev.durationMs);
      }
      expect(LocalSongStore.isLocal(song), isTrue);
      expect(LocalSongStore.isImported(song), isFalse);
    }
  });
}
