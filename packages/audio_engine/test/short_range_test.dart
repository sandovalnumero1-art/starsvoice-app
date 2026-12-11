import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:test/test.dart';

List<SungNote> span(int lo, int hi) => [for (var m = lo; m <= hi; m++) SungNote(midi: m, accuracy: 85, stability: 80)];

void main() {
  test('un rango de pocas notas no cuenta como prueba cantada', () {
    // Como en las pruebas reales que terminaron en 2-3 semitonos.
    final c = classifyVoice(isMale: true, speakingF0Hz: 110, notes: span(49, 51));
    expect(c.fromSinging, isFalse);
    expect(c.totalRange, isNull);
    expect(c.tentative, isTrue);
  });

  test('con el rango corto manda la voz hablada, no esas 3 notas', () {
    final short = classifyVoice(isMale: true, speakingF0Hz: 92, notes: span(52, 55));
    final speech = classifyVoice(isMale: true, speakingF0Hz: 92);
    expect(short.family, speech.family);
  });

  test('desde 8 semitonos cuenta como cantada y un rango completo decide', () {
    expect(classifyVoice(isMale: true, notes: span(50, 58)).fromSinging, isTrue);
    final bass = classifyVoice(isMale: true, speakingF0Hz: 98, notes: span(40, 64));
    expect(bass.fromSinging, isTrue);
    expect(bass.family, VoiceType.bajo);
  });
}
