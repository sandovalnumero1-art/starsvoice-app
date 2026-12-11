import 'dart:math' as math;
import 'dart:typed_data';

/// Resultado de un analisis de pitch sobre un buffer de audio.
class PitchResult {
  const PitchResult({required this.frequencyHz, required this.clarity});

  /// Frecuencia fundamental estimada, en Hz.
  final double frequencyHz;

  /// Confianza de la deteccion en [0, 1] (1 = señal muy periodica y clara).
  final double clarity;
}

/// Detector de tono monofonico por el algoritmo YIN (de Cheveigne & Kawahara,
/// 2002). Procesamiento de señal puro, sin IA: analiza un buffer de audio
/// mono (PCM normalizado a [-1, 1]) y estima su frecuencia fundamental.
///
/// La funcion de diferencia se calcula con FFT (autocorrelacion rapida), asi
/// se puede analizar el audio a calidad completa muchas veces por segundo.
/// Ventana de integracion fija (YIN estandar) y, si ningun valle baja del
/// umbral, se usa el minimo global cuando es suficientemente claro (paso 4
/// del paper): menos cortes en voces con aire o vibrato.
///
/// Pensado para voz cantada: rango util aproximado 60-1500 Hz (para los
/// graves conviene un buffer con al menos 2-3 periodos: 4096 muestras a
/// 44,1 kHz alcanzan desde ~58 Hz).
class PitchDetector {
  PitchDetector({this.threshold = 0.15, this.minFrequencyHz = 60, this.maxFrequencyHz = 1200, this.lowPassHz});

  /// Umbral de la funcion de diferencia normalizada. Valores mas bajos son
  /// mas estrictos (menos falsos positivos, pero pueden perder señales
  /// debiles).
  final double threshold;
  final double minFrequencyHz;
  final double maxFrequencyHz;

  /// Si se indica, filtra pasa-bajos (2 polos) antes de analizar. Los
  /// armonicos muy agudos hacen el valle de YIN tan angosto que, en notas
  /// agudas (pocas muestras por periodo), el retardo entero no lo agarra y
  /// se detecta una octava abajo. Con ~3 kHz la voz conserva lo necesario.
  final double? lowPassHz;

  /// Si ningun valle baja de [threshold], se acepta el minimo global solo si
  /// es menor que esto (claridad >= 0.65).
  static const _fallbackThreshold = 0.35;

  // Buffers reutilizados entre llamadas (mismo tamaño casi siempre).
  int _fftSize = 0;
  Float64List _re1 = Float64List(0);
  Float64List _im1 = Float64List(0);
  Float64List _re2 = Float64List(0);
  Float64List _im2 = Float64List(0);

  /// Analiza [buffer] (mono, normalizado) muestreado a [sampleRate] Hz.
  /// Devuelve null si no encuentra un tono claro (silencio, ruido, o la
  /// señal no es suficientemente periodica).
  PitchResult? detect(Float32List buffer, int sampleRate) {
    final cutoff = lowPassHz;
    if (cutoff != null && cutoff < sampleRate / 2) buffer = _lowPass(buffer, cutoff, sampleRate);
    final n = buffer.length;
    final maxTau = math.min(n ~/ 2, (sampleRate / minFrequencyHz).ceil());
    final minTau = math.max(1, (sampleRate / maxFrequencyHz).floor());
    if (maxTau <= minTau) return null;
    final w = n - maxTau; // ventana de integracion fija

    final difference = _difference(buffer, w, maxTau);

    final cmnd = Float64List(maxTau + 1);
    cmnd[0] = 1.0;
    var runningSum = 0.0;
    for (var tau = 1; tau <= maxTau; tau++) {
      runningSum += difference[tau];
      cmnd[tau] = runningSum <= 0 ? 1.0 : difference[tau] * tau / runningSum;
    }

    var tauEstimate = -1;
    for (var tau = minTau; tau <= maxTau; tau++) {
      if (cmnd[tau] < threshold) {
        while (tau + 1 <= maxTau && cmnd[tau + 1] < cmnd[tau]) {
          tau++;
        }
        tauEstimate = tau;
        break;
      }
    }
    if (tauEstimate == -1) {
      var best = minTau;
      for (var tau = minTau + 1; tau <= maxTau; tau++) {
        if (cmnd[tau] < cmnd[best]) best = tau;
      }
      if (cmnd[best] >= _fallbackThreshold) return null;
      // Con ruido el minimo global puede caer en un multiplo del periodo
      // (una o dos octavas abajo): si un submultiplo tiene un valle casi
      // igual de profundo, el periodo verdadero es ese.
      for (final k in const [3, 2]) {
        final c = _localMin(cmnd, best ~/ k, minTau, maxTau);
        if (c >= minTau && cmnd[c] < _fallbackThreshold && cmnd[c] <= cmnd[best] + 0.03) {
          best = c;
          break;
        }
      }
      tauEstimate = best;
    }

    // Tono por encima del rango (silbido, chirrido, armonico agudo del
    // piano): su periodo real es menor que minTau y YIN encuentra el valle
    // del doble (una octava abajo, dentro del rango). Si a la mitad del
    // periodo elegido hay un valle igual de profundo, no es una nota valida.
    final half = tauEstimate ~/ 2;
    if (half >= 2 && half < minTau) {
      final h = _localMin(cmnd, half, 1, maxTau);
      if (cmnd[h] < math.max(threshold, cmnd[tauEstimate] + 0.05)) return null;
    }

    // Chequeo de subarmonico: en voces graves el microfono del celular capta
    // debil la fundamental y el primer valle aparece a la mitad del periodo
    // real (una octava arriba). Si el valle en el doble del periodo es
    // claramente MAS profundo, el periodo verdadero es ese.
    final doubled = tauEstimate * 2;
    if (doubled + 2 <= maxTau) {
      var m = doubled;
      for (var k = doubled - 3; k <= doubled + 3; k++) {
        if (k > minTau && k < maxTau && cmnd[k] < cmnd[m]) m = k;
      }
      // Solo si el primer valle es "imperfecto" (una senal que de verdad
      // tiene ese periodo lo tiene casi en cero) y el del doble es mucho
      // mas profundo.
      // La diferencia cruda tambien tiene que ser mucho menor: la
      // normalizacion acumulada favorece a los retardos largos, y en notas
      // agudas con vibrato eso solo bajaba una octava una nota correcta.
      if (cmnd[tauEstimate] > 0.02 &&
          cmnd[m] < threshold &&
          cmnd[m] < cmnd[tauEstimate] * 0.5 &&
          difference[m] < difference[tauEstimate] * 0.5) {
        tauEstimate = m;
      }
    }

    final betterTau = _parabolicInterpolation(cmnd, tauEstimate, maxTau);
    final frequency = sampleRate / betterTau;
    final clarity = (1.0 - cmnd[tauEstimate]).clamp(0.0, 1.0);

    if (frequency < minFrequencyHz || frequency > maxFrequencyHz) return null;
    return PitchResult(frequencyHz: frequency, clarity: clarity);
  }

  /// d(tau) = sum_{j<w} (x_j - x_{j+tau})^2 = e(0) + e(tau) - 2 r(tau), con la
  /// correlacion r calculada por FFT.
  Float64List _difference(Float32List x, int w, int maxTau) {
    final n = x.length;
    var size = 1;
    while (size < n + w) {
      size <<= 1;
    }
    if (size != _fftSize) {
      _fftSize = size;
      _re1 = Float64List(size);
      _im1 = Float64List(size);
      _re2 = Float64List(size);
      _im2 = Float64List(size);
    } else {
      _re1.fillRange(0, size, 0);
      _im1.fillRange(0, size, 0);
      _re2.fillRange(0, size, 0);
      _im2.fillRange(0, size, 0);
    }
    for (var i = 0; i < n; i++) {
      _re1[i] = x[i];
    }
    for (var i = 0; i < w; i++) {
      _re2[i] = x[i];
    }
    _fft(_re1, _im1, false);
    _fft(_re2, _im2, false);
    // conj(A) * X
    for (var k = 0; k < size; k++) {
      final ar = _re2[k], ai = -_im2[k];
      final xr = _re1[k], xi = _im1[k];
      _re1[k] = ar * xr - ai * xi;
      _im1[k] = ar * xi + ai * xr;
    }
    _fft(_re1, _im1, true);

    // Energias con sumas acumuladas de cuadrados.
    final prefix = Float64List(n + 1);
    for (var i = 0; i < n; i++) {
      prefix[i + 1] = prefix[i] + x[i] * x[i];
    }
    final e0 = prefix[w];
    final d = Float64List(maxTau + 1);
    for (var tau = 1; tau <= maxTau; tau++) {
      final eTau = prefix[tau + w] - prefix[tau];
      final r = _re1[tau] / size;
      final value = e0 + eTau - 2 * r;
      d[tau] = value < 0 ? 0 : value;
    }
    return d;
  }

  /// FFT iterativa radix-2 en el lugar.
  static void _fft(Float64List re, Float64List im, bool inverse) {
    final n = re.length;
    for (var i = 1, j = 0; i < n; i++) {
      var bit = n >> 1;
      for (; j & bit != 0; bit >>= 1) {
        j ^= bit;
      }
      j ^= bit;
      if (i < j) {
        final tr = re[i];
        re[i] = re[j];
        re[j] = tr;
        final ti = im[i];
        im[i] = im[j];
        im[j] = ti;
      }
    }
    for (var len = 2; len <= n; len <<= 1) {
      final angle = (inverse ? 2 : -2) * math.pi / len;
      final wr = math.cos(angle), wi = math.sin(angle);
      final half = len >> 1;
      for (var i = 0; i < n; i += len) {
        var cr = 1.0, ci = 0.0;
        for (var k = 0; k < half; k++) {
          final ur = re[i + k], ui = im[i + k];
          final xr = re[i + k + half], xi = im[i + k + half];
          final vr = xr * cr - xi * ci;
          final vi = xr * ci + xi * cr;
          re[i + k] = ur + vr;
          im[i + k] = ui + vi;
          re[i + k + half] = ur - vr;
          im[i + k + half] = ui - vi;
          final ncr = cr * wr - ci * wi;
          ci = cr * wi + ci * wr;
          cr = ncr;
        }
      }
    }
  }

  static Float32List _lowPass(Float32List x, double cutoffHz, int sampleRate) {
    final a = 1 - math.exp(-2 * math.pi * cutoffHz / sampleRate);
    final out = Float32List(x.length);
    var y1 = 0.0, y2 = 0.0;
    for (var i = 0; i < x.length; i++) {
      y1 += a * (x[i] - y1);
      y2 += a * (y1 - y2);
      out[i] = y2;
    }
    return out;
  }

  /// Indice del valle mas profundo de [cmnd] a +-2 muestras de [center].
  static int _localMin(Float64List cmnd, int center, int lo, int hi) {
    var m = center.clamp(lo, hi);
    for (var k = center - 2; k <= center + 2; k++) {
      if (k >= lo && k <= hi && cmnd[k] < cmnd[m]) m = k;
    }
    return m;
  }

  double _parabolicInterpolation(Float64List cmnd, int tau, int maxTau) {
    if (tau <= 0 || tau >= maxTau) return tau.toDouble();
    final s0 = cmnd[tau - 1];
    final s1 = cmnd[tau];
    final s2 = cmnd[tau + 1];
    final denominator = 2 * s1 - s2 - s0;
    if (denominator == 0) return tau.toDouble();
    final shift = (s2 - s0) / (2 * denominator);
    return tau + shift;
  }
}
