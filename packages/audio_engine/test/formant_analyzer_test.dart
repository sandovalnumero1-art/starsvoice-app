import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:test/test.dart';

/// Aplica un filtro resonante de 2 polos (bandpass simple) centrado en
/// [frequencyHz] con ancho de banda [bandwidthHz] a la señal [input].
/// Encadenar dos de estos sobre ruido blanco imita, de forma simplificada,
/// como el tracto vocal (un filtro todo-polos) le da forma a una fuente
/// glotal de banda ancha para producir formantes -- exactamente lo que
/// LPC/Levinson-Durbin esta diseñado para recuperar.
Float64List _resonate(Float64List input, double frequencyHz, double bandwidthHz, int sampleRate) {
  final r = math.exp(-math.pi * bandwidthHz / sampleRate);
  final theta = 2 * math.pi * frequencyHz / sampleRate;
  final a1 = 2 * r * math.cos(theta);
  final a2 = -r * r;

  final out = Float64List(input.length);
  var y1 = 0.0, y2 = 0.0;
  for (var i = 0; i < input.length; i++) {
    final y = input[i] + a1 * y1 + a2 * y2;
    out[i] = y;
    y2 = y1;
    y1 = y;
  }
  return out;
}

/// Sintetiza una señal "tipo vocal": ruido blanco (fuente de banda ancha)
/// pasado por dos resonadores en cascada centrados en [f1] y [f2].
Float32List vowelLikeSignal(double f1, double f2, int sampleRate, int length, {int seed = 7}) {
  final random = math.Random(seed);
  final noise = Float64List(length);
  for (var i = 0; i < length; i++) {
    noise[i] = random.nextDouble() * 2 - 1;
  }

  final afterF1 = _resonate(noise, f1, 90, sampleRate);
  final afterF2 = _resonate(afterF1, f2, 130, sampleRate);

  var maxAbs = 0.0;
  for (final v in afterF2) {
    if (v.abs() > maxAbs) maxAbs = v.abs();
  }

  final buffer = Float32List(length);
  for (var i = 0; i < length; i++) {
    buffer[i] = maxAbs > 0 ? (afterF2[i] / maxAbs) : 0;
  }
  return buffer;
}

void main() {
  const sampleRate = 44100;
  final analyzer = FormantAnalyzer();

  test('detecta F1 y F2 aproximados en una vocal sintetica tipo /a/ (F1~700, F2~1200)', () {
    final buffer = vowelLikeSignal(700, 1200, sampleRate, 4096);
    final estimate = analyzer.analyzeFrame(buffer, sampleRate);

    expect(estimate, isNotNull);
    expect(estimate!.formant(0), closeTo(700, 200));
    expect(estimate.formant(1), closeTo(1200, 250));
  });

  test('una vocal con tracto mas corto da formantes mas separados que uno mas largo', () {
    final bright = vowelLikeSignal(400, 2400, sampleRate, 4096); // separacion ~2000 Hz
    final dark = vowelLikeSignal(500, 1000, sampleRate, 4096); // separacion ~500 Hz

    final brightEstimate = analyzer.analyzeFrame(bright, sampleRate);
    final darkEstimate = analyzer.analyzeFrame(dark, sampleRate);

    expect(brightEstimate, isNotNull);
    expect(darkEstimate, isNotNull);

    final brightSpacing = brightEstimate!.formant(1)! - brightEstimate.formant(0)!;
    final darkSpacing = darkEstimate!.formant(1)! - darkEstimate.formant(0)!;

    expect(brightSpacing, greaterThan(darkSpacing));
  });

  test('null si el frame es mas corto que el orden del filtro', () {
    final tiny = Float32List(8);
    expect(analyzer.analyzeFrame(tiny, sampleRate), isNull);
  });

  test('null con silencio', () {
    final silence = Float32List(2048);
    expect(analyzer.analyzeFrame(silence, sampleRate), isNull);
  });
}
