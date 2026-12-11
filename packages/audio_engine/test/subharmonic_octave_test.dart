import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:test/test.dart';

/// Voz sintetica: armonicos de [f0] con caida de [rolloff] dB por armonico;
/// [h1Db] baja la fundamental (microfono de celular que corta graves).
Float32List voice(double f0, {double h1Db = 0, int sr = 44100, int n = 4096}) {
  final out = Float32List(n);
  for (var k = 1; k <= 12; k++) {
    final db = -4.0 * (k - 1) + (k == 1 ? h1Db : 0);
    final amp = math.pow(10, db / 20).toDouble();
    for (var i = 0; i < n; i++) {
      out[i] += amp * math.sin(2 * math.pi * f0 * k * i / sr);
    }
  }
  return out;
}

SungNote noteFrom(Float32List frame, double detectedHz) {
  final midi = (69 + 12 * math.log(detectedHz / 440) / math.ln2).round();
  return SungNote(midi: midi, accuracy: 90, stability: 90, timbre: HarmonicAnalyzer().analyzeFrame(frame, 44100, detectedHz));
}

void main() {
  test('una nota leida una octava abajo se corrige', () {
    // Se canto Sol3 (196 Hz) pero el detector dijo Sol2 (98 Hz).
    final n = fixSubharmonicOctave(noteFrom(voice(196), 98));
    expect(n.midi, 55);
    expect(n.timbre!.amplitudesDb.first, closeTo(0, 1));
  });

  test('un grave real con la fundamental debil (microfono) no se toca', () {
    final n = fixSubharmonicOctave(noteFrom(voice(98, h1Db: -16), 98));
    expect(n.midi, 43);
  });

  test('una nota normal no se toca y se eliminan duplicados', () {
    final ok = noteFrom(voice(130.8), 130.8);
    expect(fixSubharmonicOctave(ok).midi, ok.midi);
    final fixed = fixSubharmonicOctaves([noteFrom(voice(196), 98), SungNote(midi: 55, accuracy: 70, stability: 80)]);
    expect(fixed.length, 1);
    expect(fixed.single.accuracy, 90);
  });
}
