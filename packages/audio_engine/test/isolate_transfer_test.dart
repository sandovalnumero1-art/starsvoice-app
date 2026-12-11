import 'dart:isolate';
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:test/test.dart';

import 'synthetic_voice.dart';

const _sr = 44100;

/// Igual que la app: el analisis corre en otro isolate y el resultado vuelve.
SpeechAnalysisResult? _analyze((Float32List, int, Float32List?) input) =>
    VoiceAnalyzer().analyze(input.$1, input.$2, sustainedVowel: input.$3);

void main() {
  test('el analisis de habla se puede correr en otro isolate', () async {
    final phrase = SyntheticSpeech(f0Hz: 120, tractCm: 17).build();
    final vowel = sustainedA(f0Hz: 120, tractCm: 17);
    final input = (phrase, _sr, vowel);
    final result = await Isolate.run(() => _analyze(input));
    expect(result, isNotNull);
    expect(result!.isUsable, isTrue);
    expect(result.medianFrequencyHz, closeTo(120, 6));
  });
}
