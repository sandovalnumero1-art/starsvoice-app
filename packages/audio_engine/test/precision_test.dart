import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:test/test.dart';

void main() {
  test('corrige errores de octava y descarta picos sueltos', () {
    final raw = [120.0, 118.0, 240.0, 121.0, 59.5, 122.0, 400.0, 119.0];
    final fixed = VoiceAnalyzer.foldOctaveErrors(raw);
    expect(fixed.length, 7);
    for (final f in fixed) {
      expect(f, inInclusiveRange(110, 130));
    }
  });

  test('un gallito agudo desafinado no convierte a un baritono en tenor', () {
    SungNote n(int midi, {double acc = 85, double stab = 80}) => SungNote(midi: midi, accuracy: acc, stability: stab);
    final notes = [for (var m = 43; m <= 67; m++) n(m), n(70, acc: 20, stab: 15), n(72, acc: 15, stab: 10)];
    final result = classifyVoice(speakingF0Hz: 108, notes: notes);
    expect(result.family, VoiceType.baritono);
  });
}
