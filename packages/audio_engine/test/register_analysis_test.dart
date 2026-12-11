import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:test/test.dart';

const _sr = 44100;

/// Sirena sintetica: sube de [lo] a [hi] y vuelve a bajar. Por debajo de
/// [breakMidi] es voz de pecho (muchos armonicos parejos); por encima,
/// voz de cabeza (fundamental fuerte, casi sin armonicos), con un pequeño
/// salto de tono en el quiebre, como pasa al cantar.
Float32List siren({double lo = 45, double hi = 72, double breakMidi = 62, double seconds = 9}) {
  final n = (seconds * _sr).round();
  final out = Float32List(n);
  var phase = 0.0;
  for (var i = 0; i < n; i++) {
    final u = i / n;
    final tri = u < 0.5 ? u * 2 : (1 - u) * 2;
    var midi = lo + (hi - lo) * tri;
    final head = midi >= breakMidi;
    if (head && u < 0.5) midi += 0.6; // pequeño salto al quebrar subiendo
    final f0 = 440 * math.pow(2, (midi - 69) / 12);
    phase += 2 * math.pi * f0 / _sr;
    var v = 0.0;
    for (var k = 1; k <= 14; k++) {
      final amp = head ? (k == 1 ? 1.0 : 0.08 / k) : 0.9 / k;
      if (k * f0 > 5000) break;
      v += amp * math.sin(k * phase);
    }
    out[i] = (v * 0.25).toDouble();
  }
  return out;
}

void main() {
  test('sirena: encuentra el passaggio donde cambia el registro', () {
    final r = analyzeSiren(siren(), _sr)!;
    expect(r.passaggio, isNotNull);
    expect(r.passaggio!, inInclusiveRange(60, 64));
    expect(r.lowMidi, lessThanOrEqualTo(47));
    expect(r.highMidi, greaterThanOrEqualTo(70));
    expect(r.notes.length, greaterThan(15));
  });

  test('sirena con el quiebre en otra nota: lo sigue', () {
    final r = analyzeSiren(siren(lo: 50, hi: 77, breakMidi: 67), _sr)!;
    expect(r.passaggio!, inInclusiveRange(65, 69));
  });

  test('sirena sin cambio de registro: no inventa un passaggio', () {
    final r = analyzeSiren(siren(breakMidi: 200), _sr)!;
    expect(r.passaggio, isNull);
  });

  test('silencio o muy corta: sin resultado', () {
    expect(analyzeSiren(Float32List(_sr), _sr), isNull);
  });

  test('tesitura: las frases mas comodas', () {
    final t = estimateTessitura(const [
      TessituraTrial(root: 45, inTune: 0.5, stability: 0.5, loudness: 0.05),
      TessituraTrial(root: 50, inTune: 0.9, stability: 0.85, loudness: 0.09),
      TessituraTrial(root: 55, inTune: 0.88, stability: 0.8, loudness: 0.1),
      TessituraTrial(root: 60, inTune: 0.4, stability: 0.3, loudness: 0.08),
    ])!;
    expect(t.low, 50);
    expect(t.high, 59);
    expect(estimateTessitura(const []), isNull);
  });

  test('passaggio y tesitura medidos deciden entre baritono y tenor', () {
    final notes = [for (var m = 45; m <= 69; m++) SungNote(midi: m, accuracy: 80, stability: 75)];
    final bari = classifyVoice(
      speakingF0Hz: 120, isMale: true, notes: notes,
      measuredPassaggio: 62, measuredTessitura: const NoteSpan(47, 61),
    );
    final tenor = classifyVoice(
      speakingF0Hz: 120, isMale: true, notes: notes,
      measuredPassaggio: 67, measuredTessitura: const NoteSpan(52, 66),
    );
    expect(bari.family, VoiceType.baritono);
    expect(tenor.family, VoiceType.tenor);
    expect(tenor.passaggio, 67);
    expect(tenor.tessitura!.low, 52);
  });
  test('baritono que canta mas fuerte arriba: sigue siendo baritono (el volumen no cuenta)', () {
    final tess = estimateTessitura(const [
      TessituraTrial(root: 45, inTune: 0.85, stability: 0.8, loudness: 0.04),
      TessituraTrial(root: 50, inTune: 0.9, stability: 0.85, loudness: 0.06),
      TessituraTrial(root: 55, inTune: 0.86, stability: 0.78, loudness: 0.09),
      TessituraTrial(root: 60, inTune: 0.6, stability: 0.5, loudness: 0.14),
    ])!;
    expect(tess.high, lessThanOrEqualTo(59));
    final notes = [for (var m = 43; m <= 66; m++) SungNote(midi: m, accuracy: 80, stability: 75)];
    final c = classifyVoice(speakingF0Hz: 112, isMale: true, notes: notes, measuredPassaggio: 63, measuredTessitura: tess);
    expect(c.family, VoiceType.baritono);
  });
}
