import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:test/test.dart';

const _sr = 44100;

/// Voz sintetica: suma de armonicos con las amplitudes dadas.
Float32List _voice(double f0, List<double> amps, {int length = 2048}) {
  final b = Float32List(length);
  for (var i = 0; i < length; i++) {
    var v = 0.0;
    for (var k = 0; k < amps.length; k++) {
      v += amps[k] * math.sin(2 * math.pi * f0 * (k + 1) * i / _sr);
    }
    b[i] = v * 0.2;
  }
  return b;
}

final _chestAmps = [for (var k = 1; k <= 15; k++) 1 / math.pow(k, 0.8).toDouble()];
const _headAmps = [1.0, 0.15, 0.05];

HarmonicProfile _profile(List<double> amps, double f0) => HarmonicAnalyzer().analyzeFrame(_voice(f0, amps), _sr, f0)!;

List<SungNote> _notes(int from, int to, {int? headFrom, int? mixFrom}) => [
  for (var m = from; m <= to; m++)
    SungNote(
      midi: m,
      accuracy: 88,
      stability: 85,
      timbre: _profile(
        headFrom != null && m >= headFrom
            ? _headAmps
            : mixFrom != null && m >= mixFrom
            ? const [1.0, 0.4, 0.2, 0.1, 0.05]
            : _chestAmps,
        440 * math.pow(2, (m - 69) / 12).toDouble(),
      ),
    ),
];

void main() {
  group('HarmonicAnalyzer', () {
    test('voz de pecho: H1-H2 bajo y muchos armonicos', () {
      final p = _profile(_chestAmps, 120);
      expect(p.h1h2Db, closeTo(4.8, 1.2));
      expect(p.strongHarmonics, greaterThanOrEqualTo(10));
      expect(classifyRegister(p), VoiceRegister.pecho);
    });

    test('falsete: H1-H2 alto y pocos armonicos', () {
      final p = _profile(_headAmps, 330);
      expect(p.h1h2Db, greaterThan(14));
      expect(classifyRegister(p), VoiceRegister.cabeza);
    });

    test('mas energia en armonicos altos = mas brillo (alpha ratio)', () {
      final dark = _profile([1, 0.5, 0.25, 0.1, 0.05, 0.02], 150);
      final bright = _profile([1, 0.8, 0.7, 0.6, 0.6, 0.6, 0.6, 0.5, 0.5, 0.5], 150);
      expect(bright.alphaRatioDb, greaterThan(dark.alphaRatioDb));
      expect(bright.centroidHz, greaterThan(dark.centroidHz));
    });
  });

  group('classifyVoice', () {
    test('baritono: habla ~110 Hz, pecho Sol2-Re4, cabeza desde Sol4', () {
      final r = classifyVoice(speakingF0Hz: 110, notes: _notes(43, 69, mixFrom: 63, headFrom: 67));
      expect(r.family, VoiceType.baritono);
      expect(r.subtype, contains('Barítono'));
      expect(r.chest!.high, 62);
      expect(r.passaggio, 63);
      expect(r.tessitura, isNotNull);
    });

    test('un baritono con falsete muy agudo NO se confunde con mezzo', () {
      final r = classifyVoice(speakingF0Hz: 108, notes: _notes(43, 76, headFrom: 63));
      expect(r.family, VoiceType.baritono);
      expect(r.note, contains('contratenor'));
    });

    test('tenor: habla ~132 Hz, rango Do3-Do5 con passaggio en Sol4', () {
      final r = classifyVoice(speakingF0Hz: 132, notes: _notes(48, 72, mixFrom: 67, headFrom: 70));
      expect(r.family, VoiceType.tenor);
    });

    test('soprano: habla ~220 Hz, rango Do4-Do6', () {
      final r = classifyVoice(speakingF0Hz: 220, notes: _notes(60, 84, mixFrom: 64, headFrom: 72));
      expect(r.family, VoiceType.soprano);
    });

    test('con canto la confianza es mayor que solo con habla', () {
      final speech = classifyVoice(speakingF0Hz: 110, speechTimbre: _profile(_chestAmps, 110));
      final sung = classifyVoice(speakingF0Hz: 110, notes: _notes(43, 69, mixFrom: 63, headFrom: 67));
      expect(speech.fromSinging, isFalse);
      expect(sung.confidence, greaterThan(speech.confidence));
    });

    test('todos los subtipos que devuelve existen en la enciclopedia', () {
      final names = {for (final s in voiceSubtypeCatalog) s.name};
      for (final hz in [85.0, 100.0, 120.0, 140.0, 165.0, 190.0, 225.0]) {
        final r = classifyVoice(speakingF0Hz: hz, speechTimbre: _profile(_chestAmps, hz));
        expect(names, contains(r.subtype), reason: 'subtipo "${r.subtype}" a $hz Hz');
        for (final (name, _) in r.subtypeRanking) {
          expect(names, contains(name));
        }
      }
    });
  });
}
