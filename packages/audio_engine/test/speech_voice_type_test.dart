import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:test/test.dart';

import 'synthetic_voice.dart';

const _sr = 44100;

/// Analiza frase + "aaaa" y clasifica, igual que la pantalla "Conoce tu voz".
(SpeechAnalysisResult, VoiceClassification) _run(Float32List phrase, {Float32List? vowel}) {
  final r = VoiceAnalyzer().analyze(phrase, _sr, sustainedVowel: vowel)!;
  final c = classifyVoice(
    speakingF0Hz: r.medianFrequencyHz,
    formant1Hz: r.formant1Hz,
    formant2Hz: r.formant2Hz,
    formantDispersionHz: r.formantDispersionHz,
    speechTimbre: r.timbre,
    speechQuality: r.quality,
  );
  return (r, c);
}

void main() {
  group('Descubrir tu voz: voces sinteticas con F0 y tracto vocal conocidos', () {
    // (tipo esperado, F0 al hablar, largo del tracto vocal en cm)
    const cases = [
      (VoiceType.bajo, 92.0, 18.5),
      (VoiceType.baritono, 110.0, 17.5),
      (VoiceType.tenor, 132.0, 16.8),
      (VoiceType.contralto, 170.0, 15.6),
      (VoiceType.mezzosoprano, 192.0, 15.0),
      (VoiceType.soprano, 222.0, 14.5),
    ];
    for (final (type, f0, tract) in cases) {
      test('${type.name}: F0 $f0 Hz, tracto $tract cm', () {
        final (r, c) = _run(
          SyntheticSpeech(f0Hz: f0, tractCm: tract).build(),
          vowel: sustainedA(f0Hz: f0, tractCm: tract),
        );
        // Tono: la mediana cae a menos de 4% del F0 base (la entonacion
        // sintetica oscila alrededor de el).
        expect(r.medianFrequencyHz!, closeTo(f0, f0 * 0.04));
        expect(r.lowFrequencyHz!, lessThan(r.medianFrequencyHz!));
        expect(r.highFrequencyHz!, greaterThan(r.medianFrequencyHz!));
        // Formantes y largo del tracto vocal.
        expect(r.formantDispersionHz, isNotNull);
        expect(r.tractLengthCm!, closeTo(tract, 1.0));
        expect(r.formantFrameCount, greaterThan(30));
        expect(r.issues, isEmpty);
        expect(r.isUsable, isTrue);
        // Clasificacion.
        expect(c.family, type);
        expect(c.confidence, greaterThan(0.35));
        // Con cantantes reales la voz hablada no separa tipos masculinos:
        // en hombres el resultado solo hablando es tentativo.
        expect(c.tentative, c.maleProbability > 0.5 ? isTrue : isFalse);
        expect(names, contains(c.subtype));
      });
    }

    test('mismo tono (150 Hz), distinto tracto: el largo del tracto decide hombre/mujer', () {
      final (_, male) = _run(SyntheticSpeech(f0Hz: 150, tractCm: 17.2).build());
      final (_, female) = _run(SyntheticSpeech(f0Hz: 150, tractCm: 15.2).build());
      expect(male.family, VoiceType.tenor);
      expect(male.maleProbability, greaterThan(0.6));
      expect(female.family, VoiceType.contralto);
      expect(female.maleProbability, lessThan(0.4));
    });
  });

  group('Robustez del tono al hablar', () {
    test('voz rasposa (period doubling) no baja una octava el tono', () {
      final (r, c) = _run(SyntheticSpeech(f0Hz: 140, tractCm: 17, periodDoublingEvery: 3).build());
      expect(r.medianFrequencyHz!, closeTo(140, 6));
      expect(r.lowFrequencyHz!, greaterThan(110));
      expect(c.family, isNot(VoiceType.bajo));
    });

    test('las consonantes sordas (ruido) no cuentan como voz', () {
      final (r, _) = _run(SyntheticSpeech(f0Hz: 110, tractCm: 17.5).build());
      expect(r.voicedFraction, lessThan(0.97));
      expect(r.highFrequencyHz!, lessThan(110 * 1.35));
    });

    test('ruido de fondo moderado: sigue acertando, con menos calidad', () {
      final clean = _run(SyntheticSpeech(f0Hz: 110, tractCm: 17.5).build());
      final noisy = _run(SyntheticSpeech(f0Hz: 110, tractCm: 17.5, noiseLevel: 0.02).build());
      expect(noisy.$1.medianFrequencyHz!, closeTo(110, 5));
      expect(noisy.$2.family, VoiceType.baritono);
      expect(noisy.$1.quality, lessThan(clean.$1.quality));
    });

    test('ruido blanco solo: no inventa una voz', () {
      final rnd = math.Random(5);
      final noise = Float32List.fromList([for (var i = 0; i < _sr * 3; i++) (rnd.nextDouble() * 2 - 1) * 0.1]);
      final r = VoiceAnalyzer().analyze(noise, _sr);
      expect(r == null || !r.isUsable, isTrue);
    });

    test('muy poca voz: avisa tooShort y baja la confianza', () {
      final short = SyntheticSpeech(f0Hz: 110, tractCm: 17.5, seconds: 1.1).build();
      final (r, c) = _run(short);
      expect(r.issues, contains(SpeechIssue.tooShort));
      expect(r.isUsable, isFalse);
      final (_, full) = _run(SyntheticSpeech(f0Hz: 110, tractCm: 17.5).build());
      expect(c.confidence, lessThan(full.confidence));
    });
  });

  group('Formantes por LPC (raices + ancho de banda)', () {
    test('F1-F3 de una "a" sintetica con fuente glotal', () {
      final v = sustainedA(f0Hz: 120, tractCm: 17.5);
      final e = FormantAnalyzer().analyzeFrame(Float32List.sublistView(v, 30000, 31102), _sr)!;
      expect(e.formant(0)!, closeTo(730, 730 * 0.06));
      expect(e.formant(1)!, closeTo(1090, 1090 * 0.06));
      expect(e.formant(2)!, closeTo(2440, 2440 * 0.05));
      expect(e.bandwidth(0)!, lessThan(300));
    });

    test('ΔF y largo del tracto de un tubo uniforme', () {
      // Tubo de 17,5 cm: 500, 1500, 2500, 3500 Hz -> ΔF 1000 Hz.
      final d = formantDispersion([500, 1500, 2500, 3500])!;
      expect(d, closeTo(1000, 1));
      expect(vocalTractLengthCm(d), closeTo(17.5, 0.01));
      expect(formantDispersion([500, 1500]), isNull);
    });
  });

  group('Armonicos', () {
    test('H1*-H2* corrige el efecto de F1 sobre los primeros armonicos', () {
      // Misma fuente (F0 250), vocales con F1 muy distinto: "i" (F1 cerca
      // de H1) y "a" (F1 lejos). El H1-H2 crudo cambia mucho con la vocal;
      // el corregido mucho menos.
      final analyzer = HarmonicAnalyzer();
      final fa = FormantAnalyzer();
      double gap(int vowel, {required bool corrected}) {
        final v = sustainedA(f0Hz: 250, tractCm: 14.5, vowel: vowel);
        final frame = Float32List.sublistView(v, 30000, 32048);
        final f = fa.analyzeFrame(Float32List.sublistView(v, 30473, 31575), _sr)!;
        final p = analyzer.analyzeFrame(
          frame,
          _sr,
          250,
          formantsHz: [f.formant(0)!, f.formant(1)!],
          bandwidthsHz: [f.bandwidth(0)!, f.bandwidth(1)!],
        )!;
        return corrected ? p.h1h2CorrectedDb! : p.h1h2Db;
      }

      final rawDiff = (gap(2, corrected: false) - gap(0, corrected: false)).abs();
      final corrDiff = (gap(2, corrected: true) - gap(0, corrected: true)).abs();
      expect(corrDiff, lessThan(rawDiff));
    });
  });

  group('classifyVoice con evidencias contradictorias o pobres', () {
    test('tono ambiguo sin formantes: resultado marcado como tentativo', () {
      final c = classifyVoice(speakingF0Hz: 150);
      expect(c.tentative, isTrue);
    });

    test('baja calidad de grabacion baja la confianza', () {
      final good = classifyVoice(speakingF0Hz: 110, formantDispersionHz: 990, speechQuality: 1);
      final poor = classifyVoice(speakingF0Hz: 110, formantDispersionHz: 990, speechQuality: 0.2);
      expect(poor.family, good.family);
      expect(poor.confidence, lessThan(good.confidence));
    });

    test('un ΔF absurdo (medicion rota) se ignora', () {
      final a = classifyVoice(speakingF0Hz: 110);
      final b = classifyVoice(speakingF0Hz: 110, formantDispersionHz: 3000);
      expect(b.family, a.family);
      expect(b.formantDispersionHz, isNull);
    });
  });
}

final names = {for (final s in voiceSubtypeCatalog) s.name};
