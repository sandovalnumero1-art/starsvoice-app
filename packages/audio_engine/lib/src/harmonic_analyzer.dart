import 'dart:math' as math;
import 'dart:typed_data';

/// Perfil de armonicos de una voz: cuanta energia tiene cada armonico
/// (multiplos de la fundamental) y los indicadores de timbre que se
/// derivan de eso. Todo en dB.
class HarmonicProfile {
  const HarmonicProfile({
    required this.amplitudesDb,
    required this.h1h2Db,
    required this.alphaRatioDb,
    required this.centroidHz,
    required this.strongHarmonics,
    required this.ringDb,
    this.h1h2CorrectedDb,
    this.slopeDbPerOctave = 0,
  });

  /// Nivel de cada armonico (H1, H2, ...) relativo al mas fuerte (0 dB).
  final List<double> amplitudesDb;

  /// H1 - H2: diferencia entre fundamental y segundo armonico. Es el
  /// indicador clasico del tipo de fonacion/registro: bajo (0-5 dB) en voz
  /// de pecho/modal densa, alto (>10 dB) en falsete o voz aireada.
  final double h1h2Db;

  /// Energia en 1-5 kHz vs 0-1 kHz ("alpha ratio"): mas alto = timbre mas
  /// brillante/metalico, mas bajo = mas oscuro/redondo.
  final double alphaRatioDb;

  /// Centroide espectral de los armonicos (el "centro de gravedad" del
  /// timbre), en Hz.
  final double centroidHz;

  /// Cuantos armonicos estan a menos de 30 dB del mas fuerte: voces ricas
  /// en armonicos (pecho) tienen muchos; el falsete tiene pocos.
  final int strongHarmonics;

  /// Energia de la zona del "formante del cantante" (2,4-3,6 kHz) respecto
  /// del total: el "anillo" que hace que una voz proyecte.
  final double ringDb;

  /// H1*-H2*: H1-H2 corregido por el efecto de F1/F2 (Iseli & Alwan), que
  /// en el habla inflan o achican H1 y H2 segun la vocal. Null si no se
  /// conocian los formantes del frame.
  final double? h1h2CorrectedDb;

  /// Pendiente de los armonicos (dB por octava, hasta 4 kHz). Mas plana =
  /// voz mas "densa"/brillante; mas empinada = mas suave/aireada.
  final double slopeDbPerOctave;

  /// H1-H2 corregido si existe, si no el crudo.
  double get bestH1H2Db => h1h2CorrectedDb ?? h1h2Db;

  /// Mediana de varios perfiles (uno por ventana) -> perfil estable.
  static HarmonicProfile? aggregate(List<HarmonicProfile> profiles) {
    if (profiles.isEmpty) return null;
    double median(Iterable<double> v) {
      final s = v.toList()..sort();
      final m = s.length ~/ 2;
      return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
    }

    final corrected = [
      for (final p in profiles)
        if (p.h1h2CorrectedDb != null) p.h1h2CorrectedDb!,
    ];
    final count = profiles.map((p) => p.amplitudesDb.length).reduce(math.max);
    return HarmonicProfile(
      amplitudesDb: [
        for (var k = 0; k < count; k++)
          median(profiles.map((p) => k < p.amplitudesDb.length ? p.amplitudesDb[k] : -60.0)),
      ],
      h1h2Db: median(profiles.map((p) => p.h1h2Db)),
      alphaRatioDb: median(profiles.map((p) => p.alphaRatioDb)),
      centroidHz: median(profiles.map((p) => p.centroidHz)),
      strongHarmonics: median(profiles.map((p) => p.strongHarmonics.toDouble())).round(),
      ringDb: median(profiles.map((p) => p.ringDb)),
      h1h2CorrectedDb: corrected.isEmpty ? null : median(corrected),
      slopeDbPerOctave: median(profiles.map((p) => p.slopeDbPerOctave)),
    );
  }
}

/// Mide la energia de cada armonico de la voz con el algoritmo de
/// Goertzel (una DFT evaluada solo en las frecuencias k*F0 que interesan,
/// mucho mas barata que una FFT completa). Procesamiento de señal puro.
class HarmonicAnalyzer {
  HarmonicAnalyzer({this.maxHarmonics = 16, this.maxFrequencyHz = 5000});

  final int maxHarmonics;
  final double maxFrequencyHz;

  final Map<int, Float64List> _windows = {};

  Float64List _hann(int n) => _windows.putIfAbsent(n, () {
    final w = Float64List(n);
    for (var i = 0; i < n; i++) {
      w[i] = 0.5 - 0.5 * math.cos(2 * math.pi * i / (n - 1));
    }
    return w;
  });

  double _power(Float32List x, Float64List window, double freq, int sampleRate) {
    final coeff = 2 * math.cos(2 * math.pi * freq / sampleRate);
    var s1 = 0.0;
    var s2 = 0.0;
    for (var i = 0; i < x.length; i++) {
      final s0 = x[i] * window[i] + coeff * s1 - s2;
      s2 = s1;
      s1 = s0;
    }
    return math.max(0, s1 * s1 + s2 * s2 - coeff * s1 * s2);
  }

  /// Analiza un [frame] mono cuya fundamental ya se conoce ([f0Hz], p.ej.
  /// de [PitchDetector]). Devuelve null si no hay energia util.
  ///
  /// Si se pasan [formantsHz] (F1, F2...) y sus [bandwidthsHz], tambien
  /// calcula H1*-H2* (corregido por la resonancia de los formantes).
  HarmonicProfile? analyzeFrame(
    Float32List frame,
    int sampleRate,
    double f0Hz, {
    List<double>? formantsHz,
    List<double>? bandwidthsHz,
  }) {
    if (f0Hz <= 0 || frame.length < 256) return null;
    final window = _hann(frame.length);
    final nyquistLimit = math.min(maxFrequencyHz, sampleRate / 2 - f0Hz);

    final powers = <double>[];
    final freqs = <double>[];
    for (var k = 1; k <= maxHarmonics; k++) {
      final f = f0Hz * k;
      if (f > nyquistLimit) break;
      // El F0 detectado tiene un error chico que se multiplica en los
      // armonicos altos: se prueba alrededor y se toma el pico.
      final spread = f * 0.012;
      var best = 0.0;
      for (final probe in [f - spread, f, f + spread]) {
        best = math.max(best, _power(frame, window, probe, sampleRate));
      }
      powers.add(best);
      freqs.add(f);
    }
    if (powers.length < 2) return null;

    final maxPower = powers.reduce(math.max);
    if (maxPower <= 1e-12) return null;
    double toDb(double p) => 10 * math.log(math.max(p, maxPower * 1e-6) / maxPower) / math.ln10;
    final amplitudes = [for (final p in powers) toDb(p)];

    var low = 1e-12, high = 1e-12, ring = 1e-12, total = 1e-12, weighted = 0.0;
    for (var i = 0; i < powers.length; i++) {
      final f = freqs[i];
      final p = powers[i];
      total += p;
      weighted += p * f;
      if (f < 1000) {
        low += p;
      } else {
        high += p;
      }
      if (f >= 2400 && f <= 3600) ring += p;
    }

    // Pendiente: regresion dB vs log2(f) de los armonicos hasta 4 kHz.
    var n = 0, sx = 0.0, sy = 0.0, sxx = 0.0, sxy = 0.0;
    for (var i = 0; i < amplitudes.length; i++) {
      if (freqs[i] > 4000) break;
      final x = math.log(i + 1) / math.ln2;
      n++;
      sx += x;
      sy += amplitudes[i];
      sxx += x * x;
      sxy += x * amplitudes[i];
    }
    final slopeDen = n * sxx - sx * sx;
    final slope = n >= 3 && slopeDen > 1e-9 ? (n * sxy - sx * sy) / slopeDen : 0.0;

    double? corrected;
    if (formantsHz != null && formantsHz.isNotEmpty) {
      double gain(double f) {
        var g = 0.0;
        for (var i = 0; i < math.min(2, formantsHz.length); i++) {
          final bw = bandwidthsHz != null && i < bandwidthsHz.length ? bandwidthsHz[i] : (i == 0 ? 80.0 : 100.0);
          g += _formantGainDb(f, formantsHz[i], bw, sampleRate);
        }
        return g;
      }

      corrected = (amplitudes[0] - gain(freqs[0])) - (amplitudes[1] - gain(freqs[1]));
    }

    return HarmonicProfile(
      amplitudesDb: amplitudes,
      h1h2Db: amplitudes[0] - amplitudes[1],
      h1h2CorrectedDb: corrected,
      slopeDbPerOctave: slope,
      alphaRatioDb: 10 * math.log(high / low) / math.ln10,
      centroidHz: weighted / total,
      strongHarmonics: amplitudes.where((a) => a > -30).length,
      ringDb: 10 * math.log(ring / total) / math.ln10,
    );
  }

  /// Ganancia (dB, 0 en f=0) que un formante de frecuencia [fc] y ancho
  /// [bw] le aplica a un armonico en [f] (Iseli & Alwan 2004).
  static double _formantGainDb(double f, double fc, double bw, int sampleRate) {
    final r = math.exp(-math.pi * bw / sampleRate);
    final wc = 2 * math.pi * fc / sampleRate;
    final w = 2 * math.pi * f / sampleRate;
    final num = math.pow(1 - 2 * r * math.cos(wc) + r * r, 2);
    final den = (1 - 2 * r * math.cos(w + wc) + r * r) * (1 - 2 * r * math.cos(w - wc) + r * r);
    if (den <= 0 || num <= 0) return 0;
    return 10 * math.log(num / den) / math.ln10;
  }
}
