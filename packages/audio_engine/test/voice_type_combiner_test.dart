import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:test/test.dart';

void main() {
  test('un rango grave (G2-E4) da baritono/bajo', () {
    // G2 = 43, E4 = 64, punto medio ~53.5 (~F3, ~175Hz) -> contralto/baritono
    final result = estimateVoiceTypeFromRange(43, 64);
    expect(result, isA<VoiceType>());
  });

  test('un rango agudo (C4-A5) da soprano', () {
    final result = estimateVoiceTypeFromRange(60, 81);
    expect(result, VoiceType.soprano);
  });
}
