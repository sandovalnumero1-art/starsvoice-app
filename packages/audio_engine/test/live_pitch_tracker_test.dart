import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:test/test.dart';

Float32List _tone(double hz, double seconds, {int sr = 44100}) {
  final n = (seconds * sr).round();
  final out = Float32List(n);
  for (var i = 0; i < n; i++) {
    final t = i / sr;
    // Voz sintetica: fundamental + armonicos.
    out[i] =
        0.3 *
        (math.sin(2 * math.pi * hz * t) + 0.5 * math.sin(4 * math.pi * hz * t) + 0.25 * math.sin(6 * math.pi * hz * t));
  }
  return out;
}

/// Voz sintetica mas real: vibrato de 5,5 Hz (+-30 cents), armonicos y ruido.
Float32List _voice(double hz, double seconds, {int sr = 44100, double noise = 0.03}) {
  final n = (seconds * sr).round();
  final out = Float32List(n);
  final random = math.Random(3);
  var phase = 0.0;
  for (var i = 0; i < n; i++) {
    final t = i / sr;
    final f = hz * math.pow(2, 0.3 / 12 * math.sin(2 * math.pi * 5.5 * t));
    phase += 2 * math.pi * f / sr;
    out[i] =
        0.25 * (math.sin(phase) + 0.6 * math.sin(2 * phase) + 0.35 * math.sin(3 * phase) + 0.2 * math.sin(4 * phase)) +
        noise * (random.nextDouble() * 2 - 1);
  }
  return out;
}

void main() {
  test('voz con vibrato y ruido: sigue el centro de la nota con precision', () {
    final tracker = LivePitchTracker.forNotes([55, 60, 64], sampleRate: 44100);
    final readings = tracker.add(_voice(midiToHz(57), 1.0));
    expect(readings.length, greaterThan(70));
    final mean = readings.skip(5).map((r) => r.midi).reduce((a, b) => a + b) / (readings.length - 5);
    // El promedio cae en el centro (el vibrato va y viene).
    expect((mean - 57).abs() * 100, lessThan(6));
  });

  test('voz grave con fundamental debil (microfono de celular): no se confunde una octava arriba', () {
    const sr = 44100;
    const hz = 110.0; // La2, voz masculina
    final x = Float32List(sr);
    for (var i = 0; i < x.length; i++) {
      final t = i / sr;
      // La fundamental casi no pasa por el microfono; los armonicos si.
      x[i] = 0.3 *
          (0.1 * math.sin(2 * math.pi * hz * t) +
              1.0 * math.sin(4 * math.pi * hz * t) +
              0.15 * math.sin(6 * math.pi * hz * t) +
              0.6 * math.sin(8 * math.pi * hz * t));
    }
    final p = PitchDetector(minFrequencyHz: 60, maxFrequencyHz: 1000).detect(Float32List.sublistView(x, 0, 2048), sr);
    expect(p, isNotNull);
    expect(p!.frequencyHz, closeTo(hz, 3));
    // Y una nota que de verdad es aguda sigue siendo aguda.
    final high = PitchDetector(minFrequencyHz: 60, maxFrequencyHz: 1000).detect(_tone(220, 0.05), sr);
    expect(high!.frequencyHz, closeTo(220, 3));
  });

  test('voz baja (celular lejos) igual se escucha y se sigue', () {
    final tracker = LivePitchTracker.forNotes([55, 60, 64], sampleRate: 44100);
    // Primero ruido de fondo del ambiente, despues la voz muy baja.
    final quiet = _voice(midiToHz(55), 1.0, noise: 0.002);
    for (var i = 0; i < quiet.length; i++) {
      quiet[i] *= 0.03;
    }
    final noiseOnly = Float32List(22050);
    final random = math.Random(9);
    for (var i = 0; i < noiseOnly.length; i++) {
      noiseOnly[i] = 0.0015 * (random.nextDouble() * 2 - 1);
    }
    tracker.add(noiseOnly);
    final readings = tracker.add(quiet);
    expect(readings.length, greaterThan(40));
    expect((tracker.current! - 55).abs(), lessThan(0.5));
  });

  test('responde rapido cuando la voz cambia de nota', () {
    final tracker = LivePitchTracker.forNotes([60, 64], sampleRate: 44100);
    tracker.add(_voice(midiToHz(60), 0.4, noise: 0.01));
    tracker.add(_voice(midiToHz(64), 0.09, noise: 0.01)); // 90 ms despues del salto
    expect(tracker.current, isNotNull);
    expect((tracker.current! - 64).abs(), lessThan(0.5));
  });

  test('sigue la afinacion con precision de pocos cents', () {
    final tracker = LivePitchTracker.forNotes([60, 64, 67], sampleRate: 44100);
    final readings = tracker.add(_tone(midiToHz(64.2), 0.5));
    expect(readings.length, greaterThan(15));
    for (final r in readings.skip(2)) {
      expect((r.midi - 64.2).abs() * 100, lessThan(8));
    }
  });

  test('silencio = sin lectura', () {
    final tracker = LivePitchTracker.forNotes([60], sampleRate: 44100);
    tracker.add(_tone(midiToHz(60), 0.3));
    expect(tracker.current, isNotNull);
    tracker.add(Float32List(44100 ~/ 5));
    expect(tracker.current, isNull);
  });

  test('el juez espera un tramo estable e ignora el ataque desafinado', () {
    final judge = NoteJudge(targetMidi: 64);
    expect(judge.add(62.6), isNull); // enganche desde abajo
    expect(judge.add(63.3), isNull);
    double? result;
    for (var i = 0; i < 5; i++) {
      result = judge.add(64.05 + (i.isEven ? 0.02 : -0.02));
    }
    expect(result, isNotNull);
    expect((result! - 64.05).abs(), lessThan(0.05));
  });

  test('cantar la nota una octava abajo cuenta como esa nota', () {
    final judge = NoteJudge(targetMidi: 67);
    double? result;
    for (var i = 0; i < 5; i++) {
      result = judge.add(55.1);
    }
    expect(result, closeTo(67.1, 0.01));
  });

  test('cantar largo no se confunde con ruido de fondo', () {
    final tracker = LivePitchTracker.forNotes([60, 64], sampleRate: 44100);
    tracker.add(_tone(midiToHz(62), 12));
    expect(tracker.current, isNotNull);
  });
}
