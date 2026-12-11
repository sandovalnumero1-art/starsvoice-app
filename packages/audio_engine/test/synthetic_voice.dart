import 'dart:math' as math;
import 'dart:typed_data';

/// Sintetizador de habla de prueba (modelo fuente-filtro, como Klatt):
/// tren de pulsos glotales con F0 variable -> pasabajos (pendiente glotal)
/// -> resonadores en cascada F1..F4 -> señal. Los formantes de cada vocal
/// salen de una tabla de voz masculina adulta (Hillenbrand) escalada por
/// el largo del tracto vocal [tractCm] (17,5 cm = hombre promedio).
///
/// Entre silabas mete consonantes: sordas (ruido, como "s"/"f") o
/// silencios cortos (oclusivas), para probar que el analizador las ignora.

const _vowels = <List<double>>[
  [730, 1090, 2440, 3500], // a
  [530, 1840, 2480, 3500], // e
  [270, 2290, 3010, 3600], // i
  [570, 840, 2410, 3450], // o
  [300, 870, 2240, 3400], // u
];

class SyntheticSpeech {
  SyntheticSpeech({
    required this.f0Hz,
    required this.tractCm,
    this.sampleRate = 44100,
    this.seconds = 4.5,
    this.intonationSt = 2.5,
    this.noiseLevel = 0.0,
    this.periodDoublingEvery = 0,
    this.vowels = const [0, 1, 2, 3, 4, 0, 1, 3],
    this.seed = 3,
  });

  final double f0Hz;
  final double tractCm;
  final int sampleRate;
  final double seconds;

  /// Amplitud (semitonos) de la entonacion alrededor de [f0Hz].
  final double intonationSt;

  /// RMS del ruido de fondo blanco (la voz ronda 0,1 de RMS).
  final double noiseLevel;

  /// Si > 0, cada N silabas una sale con "period doubling" (voz rasposa):
  /// pulsos alternados fuertes/debiles, que hacen que YIN mida la mitad
  /// del tono (error de octava tipico).
  final int periodDoublingEvery;

  /// Secuencia de vocales (indices de la tabla: a e i o u).
  final List<int> vowels;
  final int seed;

  Float32List build() {
    final rnd = math.Random(seed);
    final total = (seconds * sampleRate).round();
    final out = Float64List(total);
    final scale = 17.5 / tractCm;

    // 0,3 s de silencio inicial (con el ruido de fondo).
    var pos = (0.3 * sampleRate).round();
    var syllable = 0;
    while (pos < total - sampleRate * 0.25) {
      final vowelLen = ((0.16 + rnd.nextDouble() * 0.08) * sampleRate).round();
      final formants = [for (final f in _vowels[vowels[syllable % vowels.length]]) f * scale];
      final doubled = periodDoublingEvery > 0 && syllable % periodDoublingEvery == periodDoublingEvery - 1;
      final seg = _vowel(vowelLen, formants, pos / sampleRate, doubled, rnd);
      for (var i = 0; i < seg.length && pos + i < total; i++) {
        out[pos + i] += seg[i];
      }
      pos += vowelLen;
      // Consonante: sorda (ruido agudo) o pausa corta.
      final consLen = ((0.05 + rnd.nextDouble() * 0.05) * sampleRate).round();
      if (syllable.isEven) {
        var prev = 0.0;
        for (var i = 0; i < consLen && pos + i < total; i++) {
          final white = rnd.nextDouble() * 2 - 1;
          out[pos + i] += (white - prev) * 0.05; // pasaaltos: tipo "s"
          prev = white;
        }
      }
      pos += consLen;
      syllable++;
    }

    if (noiseLevel > 0) {
      for (var i = 0; i < total; i++) {
        out[i] += (rnd.nextDouble() * 2 - 1) * noiseLevel * math.sqrt(3);
      }
    }
    return Float32List.fromList(out);
  }

  /// F0 en el instante [t] (s): declinacion suave + ondulacion de entonacion.
  double f0At(double t) {
    final st = intonationSt * math.sin(2 * math.pi * t / 1.7) - 0.5 * t / seconds;
    return f0Hz * math.pow(2, st / 12);
  }

  /// Una vocal continua de [seconds] segundos.
  Float32List buildSustained([int vowel = 0]) {
    final len = (seconds * sampleRate).round();
    final formants = [for (final f in _vowels[vowel]) f * 17.5 / tractCm];
    return Float32List.fromList(_vowel(len, formants, 0, false, math.Random(seed)));
  }

  Float64List _vowel(int length, List<double> formants, double t0, bool doubled, math.Random rnd) {
    final src = Float64List(length);
    var phase = 0.0;
    var pulse = 0;
    for (var i = 0; i < length; i++) {
      phase += f0At(t0 + i / sampleRate) / sampleRate;
      if (phase >= 1) {
        phase -= 1;
        final amp = doubled && pulse.isOdd ? 0.35 : 1.0;
        src[i] = amp * (1 + (rnd.nextDouble() - 0.5) * 0.05); // shimmer leve
        pulse++;
      }
    }
    // Pendiente glotal (~ -12 dB/oct) con dos polos reales, y radiacion
    // de los labios (+6 dB/oct) con una diferencia.
    var y = _onePole(_onePole(src, 0.94), 0.94);
    final rad = Float64List(length);
    for (var i = 1; i < length; i++) {
      rad[i] = y[i] - y[i - 1];
    }
    y = rad;
    const bandwidths = [80.0, 100.0, 140.0, 200.0];
    for (var k = 0; k < formants.length; k++) {
      if (formants[k] >= sampleRate / 2 - 200) continue;
      y = _resonator(y, formants[k], bandwidths[k]);
    }
    // Envolvente (ataque/caida de 15 ms) y normalizacion a RMS ~0,1.
    final ramp = (0.015 * sampleRate).round();
    var sum = 0.0;
    for (var i = 0; i < length; i++) {
      sum += y[i] * y[i];
    }
    final gain = sum > 0 ? 0.1 / math.sqrt(sum / length) : 0;
    for (var i = 0; i < length; i++) {
      final env = math.min(1.0, math.min(i / ramp, (length - 1 - i) / ramp));
      y[i] *= gain * env;
    }
    return y;
  }

  Float64List _onePole(Float64List x, double a) {
    final y = Float64List(x.length);
    var prev = 0.0;
    for (var i = 0; i < x.length; i++) {
      prev = x[i] + a * prev;
      y[i] = prev;
    }
    return y;
  }

  Float64List _resonator(Float64List x, double f, double bw) {
    final r = math.exp(-math.pi * bw / sampleRate);
    final a1 = 2 * r * math.cos(2 * math.pi * f / sampleRate);
    final a2 = -r * r;
    final g = 1 - a1 - a2;
    final y = Float64List(x.length);
    var y1 = 0.0, y2 = 0.0;
    for (var i = 0; i < x.length; i++) {
      final v = g * x[i] + a1 * y1 + a2 * y2;
      y[i] = v;
      y2 = y1;
      y1 = v;
    }
    return y;
  }
}

/// Vocal sostenida ("aaaa" por defecto; [vowel] = indice a e i o u).
Float32List sustainedA({required double f0Hz, required double tractCm, double seconds = 2.5, int vowel = 0}) =>
    SyntheticSpeech(f0Hz: f0Hz, tractCm: tractCm, seconds: seconds, intonationSt: 0.3).buildSustained(vowel);
