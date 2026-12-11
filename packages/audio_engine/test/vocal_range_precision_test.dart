import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:test/test.dart';

const _sr = 44100;

/// Voz sintetica: armonicos que caen ~6 dB por octava (fuente glotal),
/// vibrato leve, ruido de fondo y amplitud [amp]. [h1] = peso de la
/// fundamental (en el celular las voces graves la pierden casi toda).
Float32List _voice(
  double hz,
  double seconds, {
  double h1 = 1,
  double amp = 0.25,
  double noise = 0.01,
  double vibratoCents = 20,
  int seed = 1,
}) {
  final n = (seconds * _sr).round();
  final out = Float32List(n);
  final random = math.Random(seed);
  var phase = 0.0;
  final harmonics = <double>[h1, for (var k = 2; k <= 12; k++) 1 / k];
  for (var i = 0; i < n; i++) {
    final t = i / _sr;
    final f = hz * math.pow(2, vibratoCents / 1200 * math.sin(2 * math.pi * 5.5 * t));
    phase += 2 * math.pi * f / _sr;
    var v = 0.0;
    for (var k = 0; k < harmonics.length; k++) {
      if ((k + 1) * hz > _sr / 2.2) break;
      v += harmonics[k] * math.sin((k + 1) * phase);
    }
    out[i] = amp * 0.5 * v + noise * (random.nextDouble() * 2 - 1);
  }
  return out;
}

Float32List _sine(double hz, double seconds, {double amp = 0.3}) {
  final n = (seconds * _sr).round();
  return Float32List.fromList([for (var i = 0; i < n; i++) amp * math.sin(2 * math.pi * hz * i / _sr)]);
}

Float32List _noise(double seconds, {double amp = 0.2, int seed = 7, bool lowPass = false}) {
  final random = math.Random(seed);
  final out = Float32List((seconds * _sr).round());
  var y = 0.0;
  for (var i = 0; i < out.length; i++) {
    final x = random.nextDouble() * 2 - 1;
    // Ruido grave del microfono (viento, manipulacion): pasa-bajos fuerte.
    y = lowPass ? y + 0.02 * (x - y) : x;
    out[i] = amp * (lowPass ? y * 6 : y);
  }
  return out;
}

Float32List _concat(List<Float32List> parts) {
  final out = Float32List(parts.fold(0, (a, p) => a + p.length));
  var o = 0;
  for (final p in parts) {
    out.setAll(o, p);
    o += p.length;
  }
  return out;
}

/// Pasa el audio por el tracker de la prueba de rango (en bloques como el
/// microfono) y devuelve las notas sostenidas validas.
List<HeldNote> _held(Float32List audio, {SustainedNoteDetector? detector}) {
  final tracker = LivePitchTracker.forVocalRange(sampleRate: _sr);
  final d = detector ?? SustainedNoteDetector();
  for (var o = 0; o < audio.length; o += 2048) {
    for (final r in tracker.add(Float32List.sublistView(audio, o, math.min(audio.length, o + 2048)))) {
      d.add(r);
    }
  }
  return d.finish();
}

void main() {
  group('detector de pitch en los extremos', () {
    test('graves 60-100 Hz con ventana de varios periodos', () {
      final detector = PitchDetector(minFrequencyHz: 58, maxFrequencyHz: 1500, lowPassHz: 3500);
      for (final hz in [62.0, 70.0, 82.0, 100.0]) {
        final r = detector.detect(Float32List.sublistView(_voice(hz, 0.2), 0, 4096), _sr);
        expect(r, isNotNull, reason: '$hz Hz');
        expect(r!.frequencyHz, closeTo(hz, hz * 0.01), reason: '$hz Hz');
      }
    });

    test('agudos hasta 1500 Hz', () {
      final detector = PitchDetector(minFrequencyHz: 58, maxFrequencyHz: 1500, lowPassHz: 3500);
      for (final hz in [880.0, 1200.0, 1450.0]) {
        final r = detector.detect(Float32List.sublistView(_voice(hz, 0.2), 0, 4096), _sr);
        expect(r, isNotNull, reason: '$hz Hz');
        expect(r!.frequencyHz, closeTo(hz, hz * 0.01), reason: '$hz Hz');
      }
    });

    test('error de octava: voz grave sin fundamental (microfono) no sube una octava', () {
      final detector = PitchDetector(minFrequencyHz: 58, maxFrequencyHz: 1500, lowPassHz: 3500);
      for (final hz in [70.0, 100.0]) {
        final r = detector.detect(Float32List.sublistView(_voice(hz, 0.2, h1: 0.08), 0, 4096), _sr);
        expect(r, isNotNull, reason: '$hz Hz');
        expect(r!.frequencyHz, closeTo(hz, hz * 0.015), reason: '$hz Hz');
      }
    });

    test('silbido por encima del rango no se toma como una octava abajo', () {
      final detector = PitchDetector(minFrequencyHz: 58, maxFrequencyHz: 1500, lowPassHz: 3500);
      expect(detector.detect(Float32List.sublistView(_sine(2100, 0.2), 0, 4096), _sr), isNull);
      expect(detector.detect(Float32List.sublistView(_sine(2600, 0.2), 0, 4096), _sr), isNull);
    });

    test('ruido blanco y ruido grave del microfono no dan tono', () {
      final detector = PitchDetector(minFrequencyHz: 58, maxFrequencyHz: 1500, lowPassHz: 3500);
      expect(detector.detect(Float32List.sublistView(_noise(0.2), 0, 4096), _sr), isNull);
    });
  });

  group('nota sostenida (prueba de rango)', () {
    test('voces con armonicos en 70, 100, 880 y 1200 Hz se reconocen y miden', () {
      for (final hz in [70.0, 100.0, 880.0, 1200.0]) {
        final notes = _held(_voice(hz, 1.0, h1: hz < 150 ? 0.3 : 1));
        expect(notes, hasLength(1), reason: '$hz Hz');
        expect(notes.single.midi, hzToMidi(hz).round(), reason: '$hz Hz');
        expect(notes.single.frequencyHz, closeTo(hz, hz * 0.01), reason: '$hz Hz');
        expect(notes.single.durationSeconds, greaterThan(0.7), reason: '$hz Hz');
      }
    });

    test('silencio, ruido blanco y ruido grave del microfono: ninguna nota', () {
      expect(_held(Float32List(_sr)), isEmpty);
      expect(_held(_noise(1.5)), isEmpty);
      expect(_held(_noise(1.5, amp: 0.05, lowPass: true)), isEmpty);
    });

    test('un silbido sostenido por encima del rango no se toma como nota aguda', () {
      expect(_held(_sine(2100, 1.5)), isEmpty);
      expect(_held(_sine(2900, 1.5)), isEmpty);
    });

    test('una nota de 200 ms no cuenta; sostenida medio segundo si', () {
      expect(_held(_concat([_voice(220, 0.2), Float32List(_sr ~/ 2)])), isEmpty);
      expect(_held(_concat([_voice(220, 0.55), Float32List(_sr ~/ 2)])), hasLength(1));
    });

    test('un chirrido o grito breve no se toma como extremo', () {
      final d = SustainedNoteDetector();
      _held(
        _concat([
          _voice(330, 0.8),
          _voice(1250, 0.12, amp: 0.5), // chirrido agudo
          _voice(330, 0.8, seed: 2),
          _voice(65, 0.1, h1: 0.3, amp: 0.5), // golpe grave
          _voice(330, 0.6, seed: 3),
        ]),
        detector: d,
      );
      expect(d.highest!.midi, hzToMidi(330).round());
      expect(d.lowest!.midi, hzToMidi(330).round());
    });

    test('saltos de octava sueltos dentro de una nota no la cortan', () {
      final d = SustainedNoteDetector(minHoldSeconds: 0.35);
      for (var i = 0; i < 40; i++) {
        final midi = i == 12 || i == 25 ? 57.0 : 45.0; // 2 lecturas una octava arriba
        d.add(PitchReading(midi: midi, clarity: 0.9, rms: 0.05, seconds: i * 0.023));
      }
      final notes = d.finish();
      expect(notes, hasLength(1));
      expect(notes.single.midi, 45);
      expect(notes.single.durationSeconds, greaterThan(0.85));
    });

    test('el extremo es la nota sostenida mas grave/aguda, no el ultimo instante', () {
      final d = SustainedNoteDetector();
      _held(
        _concat([
          _voice(midiToHz(48), 0.7),
          _voice(midiToHz(45), 0.7, seed: 2),
          _voice(midiToHz(43), 0.15, seed: 3), // se cae: no llego a sostenerla
          Float32List(_sr ~/ 4),
        ]),
        detector: d,
      );
      expect(d.lowest!.midi, 45);
      expect(d.highest!.midi, 48);
    });

    test('voz debil (lejos del celular) igual cuenta; casi inaudible no', () {
      expect(_held(_voice(196, 0.8, amp: 0.02, noise: 0.001)), hasLength(1));
      expect(_held(_voice(196, 0.8, amp: 0.001, noise: 0.0002)), isEmpty);
    });
  });

  group('modo guiado: eco del piano', () {
    /// Nota de piano: armonicos con caida exponencial.
    Float32List piano(double hz, double seconds) {
      final n = (seconds * _sr).round();
      return Float32List.fromList([
        for (var i = 0; i < n; i++)
          0.3 *
              math.exp(-i / _sr * 4) *
              (math.sin(2 * math.pi * hz * i / _sr) + 0.4 * math.sin(4 * math.pi * hz * i / _sr)),
      ]);
    }

    test('la cola del piano en la nota guia no cuenta como voz', () {
      final notes = _held(piano(midiToHz(50), 1.2), detector: SustainedNoteDetector(referenceMidi: 50));
      expect(notes, isEmpty);
    });

    test('la voz sostenida en la misma nota del piano si cuenta', () {
      final audio = _concat([piano(midiToHz(50), 0.25), _voice(midiToHz(50), 0.9)]);
      final notes = _held(audio, detector: SustainedNoteDetector(referenceMidi: 50, ignoreUntilSeconds: 0.15));
      expect(notes, hasLength(1));
      expect(notes.single.midi, 50);
    });
  });

  group('VocalRangeTest y resumen', () {
    test('reintentar el extremo grave rehace solo esa fase', () {
      final test0 = VocalRangeTest(startMidi: 57, maxAttemptsPerNote: 1);
      test0.submitAttempt(matched: true); // 57
      test0.submitAttempt(matched: true); // 56
      test0.submitAttempt(matched: false); // falla 55 -> sube
      test0.submitAttempt(matched: true); // 58
      test0.submitAttempt(matched: false); // falla 59 -> termina
      expect(test0.isFinished, isTrue);
      expect(test0.lowestConfirmedMidi, 56);

      final from = test0.retryExtreme(low: true);
      expect(from, 57);
      expect(test0.phase, VocalRangeTestPhase.descending);
      test0.submitAttempt(matched: true); // 57
      test0.submitAttempt(matched: true); // 56
      test0.submitAttempt(matched: true); // 55
      test0.submitAttempt(matched: false); // 54
      expect(test0.isFinished, isTrue);
      expect(test0.lowestConfirmedMidi, 55);
      expect(test0.highestConfirmedMidi, 58);
    });

    test('resumen: semitonos, octavas, Hz y tesitura interior', () {
      final s = VocalRangeSummary(lowestMidi: 43, highestMidi: 67);
      expect(s.semitones, 24);
      expect(s.octaves, 2);
      expect(s.lowestHz, closeTo(98, 0.1));
      final c = s.comfortable();
      expect(c.low, greaterThan(43));
      expect(c.high, lessThan(67));
      expect(c.low, lessThan(c.high));
      // Una tesitura medida dentro del rango tiene prioridad.
      expect(s.comfortable(measured: const NoteSpan(48, 60)).low, 48);
    });
  });
}
