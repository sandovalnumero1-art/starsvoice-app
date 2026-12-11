import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:test/test.dart';

Float32List sineWave(double frequencyHz, int sampleRate, int length) {
  final buffer = Float32List(length);
  for (var i = 0; i < length; i++) {
    buffer[i] = math.sin(2 * math.pi * frequencyHz * i / sampleRate);
  }
  return buffer;
}

void main() {
  const sampleRate = 44100;
  final detector = PitchDetector();

  test('detecta A4 (440 Hz) en una senoidal pura', () {
    final buffer = sineWave(440, sampleRate, 2048);
    final result = detector.detect(buffer, sampleRate);

    expect(result, isNotNull);
    expect(result!.frequencyHz, closeTo(440, 2));
    expect(result.clarity, greaterThan(0.8));
  });

  test('detecta C3 (130.81 Hz), grave y con periodo mas largo', () {
    final buffer = sineWave(130.81, sampleRate, 4096);
    final result = detector.detect(buffer, sampleRate);

    expect(result, isNotNull);
    expect(result!.frequencyHz, closeTo(130.81, 1));
  });

  test('devuelve null con silencio', () {
    final buffer = Float32List(2048);
    final result = detector.detect(buffer, sampleRate);
    expect(result, isNull);
  });

  test('devuelve null con ruido blanco (no periodico)', () {
    final random = math.Random(42);
    final buffer = Float32List(2048);
    for (var i = 0; i < buffer.length; i++) {
      buffer[i] = random.nextDouble() * 2 - 1;
    }
    final result = detector.detect(buffer, sampleRate);
    expect(result, isNull);
  });

  group('FrequencyToNote', () {
    const converter = FrequencyToNote();

    test('440 Hz es A4 exacto (midi 69), 0 cents', () {
      final match = converter.convert(440);
      expect(match.midiNote, 69);
      expect(match.centsOff, closeTo(0, 0.01));
      expect(match.isInTune, isTrue);
    });

    test('436 Hz es A4 pero unos cents bajo', () {
      final match = converter.convert(436);
      expect(match.midiNote, 69);
      expect(match.centsOff, lessThan(0));
      expect(match.isInTune, isFalse);
    });

    test('261.63 Hz (Do central) es midi 60', () {
      final match = converter.convert(261.63);
      expect(match.midiNote, 60);
    });
  });
}
