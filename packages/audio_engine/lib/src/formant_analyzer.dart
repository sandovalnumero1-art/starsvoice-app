import 'dart:math' as math;
import 'dart:typed_data';

/// Estimacion de formantes (resonancias del tracto vocal) de un frame de
/// audio. [frequenciesHz] esta ordenada ascendente; [0] es F1, [1] es F2,
/// etc. (cuando hay suficientes resonancias detectadas). [bandwidthsHz]
/// trae el ancho de banda de cada una (vacio si se uso el metodo de picos).
class FormantEstimate {
  const FormantEstimate({required this.frequenciesHz, this.bandwidthsHz = const []});

  final List<double> frequenciesHz;
  final List<double> bandwidthsHz;

  double? formant(int index) => index < frequenciesHz.length ? frequenciesHz[index] : null;
  double? bandwidth(int index) => index < bandwidthsHz.length ? bandwidthsHz[index] : null;
}

/// Estima formantes por LPC (Linear Predictive Coding), como Praat:
/// 1. filtro anti-alias + remuestreo a ~11 kHz (los formantes F1-F4 estan
///    por debajo de ~5 kHz),
/// 2. pre-enfasis (compensa la caida de -6 dB/oct de la fuente glotal),
/// 3. ventana de Hamming + autocorrelacion + Levinson-Durbin, con orden
///    ~2 + fs/1000,
/// 4. raices del polinomio predictor: cada par de raices complejas es una
///    resonancia con frecuencia = angulo y ancho de banda = -ln|z|·fs/π. Se
///    descartan las de ancho de banda grande (no son formantes, son la
///    pendiente general del espectro).
/// Si las raices no convergen, cae a la busqueda de picos en la envolvente.
class FormantAnalyzer {
  FormantAnalyzer({this.order, this.preEmphasis = 0.97, this.targetSampleRateHz = 11000, this.maxBandwidthHz = 600});

  /// Orden del filtro LPC. Null = regla practica 2 + fs/1000 (fs ya
  /// remuestreada): ~2 polos por formante mas un par para la pendiente.
  final int? order;

  /// Coeficiente del filtro de pre-enfasis.
  final double preEmphasis;

  /// Tasa a la que se remuestrea antes del LPC.
  final int targetSampleRateHz;

  /// Resonancias con un ancho de banda mayor no se consideran formantes.
  final double maxBandwidthHz;

  final Map<int, Float64List> _lowPass = {};

  /// Analiza un [frame] mono normalizado, muestreado a [sampleRate] Hz.
  /// Devuelve null si el frame es muy corto o no hay energia suficiente.
  FormantEstimate? analyzeFrame(Float32List frame, int sampleRate, {double minHz = 200, double maxHz = 5000}) {
    final decimation = math.max(1, (sampleRate / targetSampleRateHz).round());
    final effectiveRate = sampleRate / decimation;
    final p = order ?? (2 + effectiveRate / 1000).round();
    final downsampled = _decimate(frame, decimation);
    if (downsampled.length <= p * 2) return null;

    final windowed = _preEmphasizeAndWindow(downsampled);
    final autocorr = _autocorrelate(windowed, p);
    if (autocorr[0] <= 1e-12) return null;
    // Piso de ruido minimo (lag window): evita polos degenerados cuando la
    // señal es casi una suma de senoides puras.
    autocorr[0] *= 1.0001;

    final lpc = _levinsonDurbin(autocorr, p);
    if (lpc == null) return null;

    final upper = math.min(maxHz, effectiveRate / 2 - 50);
    final roots = _resonances(lpc, effectiveRate, minHz, upper);
    if (roots != null && roots.$1.isNotEmpty) {
      return FormantEstimate(frequenciesHz: roots.$1, bandwidthsHz: roots.$2);
    }
    final peaks = _spectralPeaks(lpc, effectiveRate, minHz, upper);
    if (peaks.isEmpty) return null;
    return FormantEstimate(frequenciesHz: peaks);
  }

  /// FIR pasabajos (sinc con ventana de Blackman) evaluado solo en las
  /// muestras que sobreviven al diezmado.
  Float64List _decimate(Float32List input, int factor) {
    if (factor <= 1) return Float64List.fromList(input);
    final taps = _lowPass.putIfAbsent(factor, () {
      final n = 8 * factor + 1;
      final h = Float64List(n);
      final fc = 0.45 / factor; // ciclos/muestra
      final mid = (n - 1) / 2;
      var sum = 0.0;
      for (var i = 0; i < n; i++) {
        final x = i - mid;
        final sinc = x == 0 ? 2 * fc : math.sin(2 * math.pi * fc * x) / (math.pi * x);
        final w = 0.42 - 0.5 * math.cos(2 * math.pi * i / (n - 1)) + 0.08 * math.cos(4 * math.pi * i / (n - 1));
        h[i] = sinc * w;
        sum += h[i];
      }
      for (var i = 0; i < n; i++) {
        h[i] /= sum;
      }
      return h;
    });
    final half = taps.length ~/ 2;
    final outLength = input.length ~/ factor;
    final out = Float64List(outLength);
    for (var i = 0; i < outLength; i++) {
      final center = i * factor;
      var acc = 0.0;
      for (var k = 0; k < taps.length; k++) {
        final j = center + k - half;
        if (j < 0 || j >= input.length) continue;
        acc += taps[k] * input[j];
      }
      out[i] = acc;
    }
    return out;
  }

  Float64List _preEmphasizeAndWindow(Float64List input) {
    final n = input.length;
    final out = Float64List(n);
    out[0] = input[0];
    for (var i = 1; i < n; i++) {
      out[i] = input[i] - preEmphasis * input[i - 1];
    }
    for (var i = 0; i < n; i++) {
      out[i] *= 0.54 - 0.46 * math.cos(2 * math.pi * i / (n - 1));
    }
    return out;
  }

  List<double> _autocorrelate(Float64List signal, int maxLag) {
    final r = List<double>.filled(maxLag + 1, 0);
    final n = signal.length;
    for (var lag = 0; lag <= maxLag; lag++) {
      var sum = 0.0;
      for (var i = 0; i < n - lag; i++) {
        sum += signal[i] * signal[i + lag];
      }
      r[lag] = sum;
    }
    return r;
  }

  /// Recursion de Levinson-Durbin: coeficientes `a[1..order]` del predictor
  /// (con `a[0] = 1`, convencion A(z) = 1 + sum a[k] z^-k).
  List<double>? _levinsonDurbin(List<double> r, int order) {
    final a = List<double>.filled(order + 1, 0);
    a[0] = 1;
    var error = r[0];

    for (var i = 1; i <= order; i++) {
      var acc = r[i];
      for (var j = 1; j < i; j++) {
        acc += a[j] * r[i - j];
      }
      if (error <= 0) return null;
      final reflection = -acc / error;

      final updated = List<double>.from(a);
      for (var j = 1; j < i; j++) {
        updated[j] = a[j] + reflection * a[i - j];
      }
      updated[i] = reflection;
      for (var j = 0; j <= i; j++) {
        a[j] = updated[j];
      }

      error *= (1 - reflection * reflection);
      if (error <= 0) return null;
    }
    return a;
  }

  /// Raices de z^p + a1 z^(p-1) + ... + ap por Durand-Kerner. Devuelve
  /// (frecuencias, anchos de banda) ordenados por frecuencia, o null si no
  /// convergio.
  (List<double>, List<double>)? _resonances(List<double> a, double fs, double minHz, double maxHz) {
    final p = a.length - 1;
    final re = Float64List(p);
    final im = Float64List(p);
    // Arranque clasico: potencias de un complejo que no es raiz de la unidad.
    var cr = 1.0, ci = 0.0;
    for (var k = 0; k < p; k++) {
      re[k] = cr;
      im[k] = ci;
      final nr = cr * 0.4 - ci * 0.9;
      ci = cr * 0.9 + ci * 0.4;
      cr = nr;
    }

    var converged = false;
    for (var iter = 0; iter < 500; iter++) {
      var maxDelta = 0.0;
      for (var k = 0; k < p; k++) {
        // P(z) por Horner.
        var pr = 1.0, pi = 0.0;
        for (var j = 1; j <= p; j++) {
          final tr = pr * re[k] - pi * im[k] + a[j];
          pi = pr * im[k] + pi * re[k];
          pr = tr;
        }
        // Producto de (z_k - z_j).
        var qr = 1.0, qi = 0.0;
        for (var j = 0; j < p; j++) {
          if (j == k) continue;
          final dr = re[k] - re[j], di = im[k] - im[j];
          final tr = qr * dr - qi * di;
          qi = qr * di + qi * dr;
          qr = tr;
        }
        final den = qr * qr + qi * qi;
        if (den < 1e-300) continue;
        final deltaR = (pr * qr + pi * qi) / den;
        final deltaI = (pi * qr - pr * qi) / den;
        re[k] -= deltaR;
        im[k] -= deltaI;
        maxDelta = math.max(maxDelta, deltaR.abs() + deltaI.abs());
      }
      if (maxDelta < 1e-11) {
        converged = true;
        break;
      }
    }
    if (!converged) return null;

    final found = <(double, double)>[];
    for (var k = 0; k < p; k++) {
      if (im[k] <= 1e-9) continue;
      final radius = math.sqrt(re[k] * re[k] + im[k] * im[k]);
      if (radius >= 1 || radius <= 0) continue;
      final freq = math.atan2(im[k], re[k]) * fs / (2 * math.pi);
      final bw = -math.log(radius) * fs / math.pi;
      if (freq < minHz || freq > maxHz || bw > maxBandwidthHz) continue;
      found.add((freq, bw));
    }
    found.sort((x, y) => x.$1.compareTo(y.$1));
    return ([for (final f in found) f.$1], [for (final f in found) f.$2]);
  }

  /// Plan B: maximos locales de la envolvente 1/|A(e^{jw})|^2.
  List<double> _spectralPeaks(List<double> lpc, double sampleRate, double minHz, double maxHz) {
    const bins = 512;
    final nyquist = sampleRate / 2;
    final magnitude = List<double>.filled(bins, 0);

    for (var b = 0; b < bins; b++) {
      final freq = b / bins * nyquist;
      final omega = 2 * math.pi * freq / sampleRate;
      var re = 1.0;
      var im = 0.0;
      for (var k = 1; k < lpc.length; k++) {
        re += lpc[k] * math.cos(-omega * k);
        im += lpc[k] * math.sin(-omega * k);
      }
      final denom = re * re + im * im;
      magnitude[b] = denom > 1e-12 ? 1 / denom : 0;
    }

    final peaks = <double>[];
    for (var b = 1; b < bins - 1; b++) {
      final freq = b / bins * nyquist;
      if (freq < minHz || freq > maxHz) continue;
      if (magnitude[b] > magnitude[b - 1] && magnitude[b] > magnitude[b + 1]) {
        peaks.add(freq);
      }
    }
    return peaks;
  }
}

/// Distancia media entre formantes (ΔF, "formant spacing") estimada por
/// regresion de F_i = (2i-1)/2 · ΔF (tubo uniforme cerrado en la glotis).
/// Depende sobre todo del LARGO del tracto vocal, no de la vocal: es la
/// pista acustica del tamaño de la laringe/faringe.
double? formantDispersion(List<double> formantsHz) {
  if (formantsHz.length < 3) return null;
  var num = 0.0, den = 0.0;
  for (var i = 0; i < formantsHz.length; i++) {
    final w = (2 * i + 1) / 2;
    num += w * formantsHz[i];
    den += w * w;
  }
  return num / den;
}

/// Largo del tracto vocal (cm) a partir de ΔF: L = c / (2·ΔF), c = 35000 cm/s.
double vocalTractLengthCm(double dispersionHz) => 35000 / (2 * dispersionHz);
