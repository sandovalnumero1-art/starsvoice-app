import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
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

  group('VoiceAnalyzer', () {
    final analyzer = VoiceAnalyzer();

    test('una voz sostenida y estable da stabilityCents bajo', () {
      final buffer = sineWave(120, sampleRate, 2048 * 4);
      final result = analyzer.analyze(buffer, sampleRate);

      expect(result, isNotNull);
      expect(result!.meanFrequencyHz, closeTo(120, 2));
      expect(result.stabilityCents, lessThan(5));
      expect(result.voicedFraction, 1.0);
    });

    test('una frase corta rodeada de silencio SI cuenta como voz (el silencio no penaliza)', () {
      // 5 s a 44.1 kHz ~ 108 ventanas; la voz ocupa solo ~2 s en el medio.
      final buffer = Float32List(2048 * 108);
      final voice = sineWave(130, sampleRate, 2048 * 40);
      for (var i = 0; i < voice.length; i++) {
        buffer[2048 * 30 + i] = voice[i] * 0.2;
      }
      final result = analyzer.analyze(buffer, sampleRate);

      expect(result, isNotNull);
      expect(result!.voicedFraction, greaterThan(0.9));
      expect(result.voicedWindowCount, greaterThanOrEqualTo(30));
      expect(result.meanFrequencyHz, closeTo(130, 3));
    });

    test('voz muy baja (microfono con poca ganancia) igual se detecta', () {
      final quiet = sineWave(110, sampleRate, 2048 * 10);
      for (var i = 0; i < quiet.length; i++) {
        quiet[i] *= 0.01;
      }
      final result = analyzer.analyze(quiet, sampleRate);

      expect(result, isNotNull);
      expect(result!.meanFrequencyHz, closeTo(110, 3));
    });

    test('silencio digital devuelve null', () {
      expect(analyzer.analyze(Float32List(2048 * 10), sampleRate), isNull);
    });

    test('null si el buffer es mas corto que una ventana', () {
      final buffer = Float32List(100);
      expect(analyzer.analyze(buffer, sampleRate), isNull);
    });
  });

  group('estimatePreliminaryVoiceType', () {
    test('frecuencias graves dan bajo/baritono', () {
      expect(estimatePreliminaryVoiceType(80), VoiceType.bajo);
      expect(estimatePreliminaryVoiceType(100), VoiceType.baritono);
    });

    test('frecuencias agudas dan mezzosoprano/soprano', () {
      expect(estimatePreliminaryVoiceType(190), VoiceType.mezzosoprano);
      expect(estimatePreliminaryVoiceType(230), VoiceType.soprano);
    });

    test('sin formantes usa solo el tono (comportamiento previo)', () {
      expect(estimatePreliminaryVoiceType(100), VoiceType.baritono);
    });

    test('formantes muy separados (tracto corto) empujan la estimacion hacia voces mas agudas', () {
      // 100 Hz solo -> baritono. Con formantes muy separados (F2-F1 ~1400,
      // tipico de un tracto vocal corto) la estimacion combinada sube.
      final withoutFormants = estimatePreliminaryVoiceType(100);
      final withBrightFormants = estimatePreliminaryVoiceType(100, formant1Hz: 500, formant2Hz: 1900);

      expect(withoutFormants, VoiceType.baritono);
      expect(withBrightFormants.index, greaterThan(withoutFormants.index));
    });

    test('formantes muy juntos (tracto largo) empujan la estimacion hacia voces mas graves', () {
      // 190 Hz solo -> mezzosoprano. Con formantes muy juntos (F2-F1 ~600,
      // tipico de un tracto vocal largo) la estimacion combinada baja.
      final withoutFormants = estimatePreliminaryVoiceType(190);
      final withDarkFormants = estimatePreliminaryVoiceType(190, formant1Hz: 500, formant2Hz: 1100);

      expect(withoutFormants, VoiceType.mezzosoprano);
      expect(withDarkFormants.index, lessThan(withoutFormants.index));
    });

    test('ignora formantes invertidos (F2 <= F1, dato invalido) y usa solo el tono', () {
      expect(estimatePreliminaryVoiceType(100, formant1Hz: 1000, formant2Hz: 900), VoiceType.baritono);
    });
  });

  group('VocalRangeTest', () {
    test('desciende mientras matchea y confirma el limite grave', () {
      final test0 = VocalRangeTest(startMidi: 60, maxAttemptsPerNote: 2);

      // Matchea 5 notas descendiendo: 60..56
      for (var i = 0; i < 5; i++) {
        test0.submitAttempt(matched: true);
      }
      expect(test0.lowestConfirmedMidi, 56);
      expect(test0.phase, VocalRangeTestPhase.descending);
      expect(test0.currentTargetMidi, 55);

      // Falla 2 veces seguidas en 55 -> pasa a ascendente desde 61
      test0.submitAttempt(matched: false);
      expect(test0.phase, VocalRangeTestPhase.descending);
      test0.submitAttempt(matched: false);
      expect(test0.phase, VocalRangeTestPhase.ascending);
      expect(test0.currentTargetMidi, 61);
      expect(test0.lowestConfirmedMidi, 56);
    });

    test('termina tras fallar en ambas fases', () {
      final test0 = VocalRangeTest(startMidi: 60, maxAttemptsPerNote: 1);

      test0.submitAttempt(matched: false); // falla descendente -> ascendente
      expect(test0.phase, VocalRangeTestPhase.ascending);

      test0.submitAttempt(matched: true); // confirma 61
      expect(test0.highestConfirmedMidi, 61);

      test0.submitAttempt(matched: false); // falla ascendente -> termina
      expect(test0.isFinished, isTrue);
      expect(test0.lowestConfirmedMidi, isNull);
      expect(test0.highestConfirmedMidi, 61);
    });
  });

  group('ToneGenerator', () {
    test('genera un WAV valido con el header esperado', () {
      final wav = const ToneGenerator().generateWav(440, duration: const Duration(milliseconds: 100));

      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      expect(wav.length, greaterThan(44));

      final expectedSamples = (44100 * 100 / 1000).round();
      expect(wav.length, 44 + expectedSamples * 2);
    });
  });
}
