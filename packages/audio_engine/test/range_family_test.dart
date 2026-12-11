import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:test/test.dart';

VoiceClassification sing(int lo, int hi, {double? f0}) => classifyVoice(
  speakingF0Hz: f0,
  isMale: true,
  notes: [for (var m = lo; m <= hi; m++) SungNote(midi: m, accuracy: 85, stability: 80)],
);

void main() {
  // Los graves dependen del cuerpo (largo de las cuerdas); los agudos, del
  // entrenamiento y del falsete: el extremo grave pesa mas.
  test('un bajo que llega a Fa2 sale bajo aunque cante agudos', () {
    expect(sing(40, 69, f0: 95).family, VoiceType.bajo);
    expect(sing(41, 67).family, VoiceType.bajo);
  });
  test('baritonos y tenores no cambian', () {
    expect(sing(43, 69, f0: 112).family, VoiceType.baritono);
    expect(sing(45, 67).family, VoiceType.baritono);
    expect(sing(48, 72, f0: 130).family, VoiceType.tenor);
    expect(sing(47, 69).family, VoiceType.tenor);
  });
}
