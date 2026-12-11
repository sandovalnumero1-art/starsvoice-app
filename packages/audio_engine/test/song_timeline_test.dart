import 'package:audio_engine/audio_engine.dart';
import 'package:test/test.dart';

void main() {
  test('SongTimeline.fromJson parsea notas en orden', () {
    final timeline = SongTimeline.fromJson({
      'notes': [
        {'text': 'la', 'midi': 64, 'duration_ms': 600},
        {'text': 'la', 'midi': 67, 'duration_ms': 600},
      ],
    });

    expect(timeline.notes.length, 2);
    expect(timeline.notes[0].midiNote, 64);
    expect(timeline.notes[1].durationMs, 600);
  });
}
