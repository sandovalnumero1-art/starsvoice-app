import 'package:audio_engine/audio_engine.dart';
import 'package:test/test.dart';

void main() {
  test('juzga con la mediana del tramo e ignora ataque y final', () {
    final window = SungNoteWindow(targetMidi: 64, expectedReadings: 20);
    window.add(62.5, 0.05); // ataque desde abajo
    for (var i = 0; i < 16; i++) {
      window.add(64.1, 0.1 + i * 0.023);
    }
    window.add(62.0, 0.5); // final que se cae
    expect(window.sungMidi, closeTo(64.1, 0.01));
    expect(window.firstReadingAt, 0.05);
  });

  test('si casi no canto, no hay nota', () {
    final window = SungNoteWindow(targetMidi: 64, expectedReadings: 40);
    window.add(64, 0.1);
    window.add(64, 0.2);
    window.add(64, 0.3);
    expect(window.sungMidi, isNull);
  });
}
