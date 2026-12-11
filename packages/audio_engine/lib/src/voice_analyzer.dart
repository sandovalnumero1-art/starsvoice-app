import 'dart:math' as math;
import 'dart:typed_data';

import 'formant_analyzer.dart';
import 'harmonic_analyzer.dart';
import 'pitch_detector.dart';

/// Problemas de calidad detectados en la grabacion. La app los traduce a
/// consejos ("acercate al microfono", "grabá otra frase"...).
enum SpeechIssue {
  /// Poca voz util (menos de [VoiceAnalyzer.minVoicedSeconds]).
  tooShort,

  /// Nivel muy bajo: microfono lejos o tapado.
  tooQuiet,

  /// Mucho ruido de fondo / voz poco periodica.
  noisy,

  /// La señal satura (microfono demasiado cerca o voz muy fuerte).
  clipping,

  /// El tono salto mucho (muchas correcciones de octava o rango enorme).
  unstablePitch,

  /// Pocas vocales estables: los formantes (timbre) son poco confiables.
  fewVowels,

  /// La voz cambio entre la primera y la segunda mitad de la grabacion
  /// (tipico de una voz impostada que se "escapa" a la natural).
  inconsistentVoice,
}

/// Resultado del analisis de una muestra de habla (no cantada).
class SpeechAnalysisResult {
  const SpeechAnalysisResult({
    required this.meanFrequencyHz,
    required this.stabilityCents,
    required this.voicedFraction,
    this.voicedWindowCount = 0,
    this.formant1Hz,
    this.formant2Hz,
    this.formant3Hz,
    this.formantDispersionHz,
    this.formantFrameCount = 0,
    this.medianFrequencyHz,
    this.lowFrequencyHz,
    this.highFrequencyHz,
    this.voicedSeconds = 0,
    this.snrDb,
    this.quality = 1,
    this.issues = const [],
    this.timbre,
  });

  /// Frecuencia fundamental MEDIANA: robusta frente a errores de octava
  /// puntuales o picos de entonacion.
  final double? medianFrequencyHz;

  /// Percentiles 10 y 90 del tono al hablar (rango habitual de entonacion).
  final double? lowFrequencyHz;
  final double? highFrequencyHz;

  /// Perfil de armonicos de la voz hablada (peso, brillo, registro).
  final HarmonicProfile? timbre;

  /// Cantidad de ventanas donde se detecto un tono claro (y consistente).
  final int voicedWindowCount;

  /// Segundos de voz con tono claro (lo que realmente sirve para analizar).
  final double voicedSeconds;

  /// Frecuencia fundamental promedio (geometrica) de los tramos con voz.
  final double meanFrequencyHz;

  /// Desviacion estandar del pitch, en cents. Mas bajo = voz mas estable.
  final double stabilityCents;

  /// Fraccion de las ventanas CON ENERGIA (sin contar el silencio
  /// antes/despues de la frase) donde se detecto un tono claro.
  final double voicedFraction;

  /// Formantes F1-F3: mediana sobre vocales estables. Null si no hubo
  /// suficientes ventanas con resonancias claras.
  final double? formant1Hz;
  final double? formant2Hz;
  final double? formant3Hz;

  /// Distancia media entre formantes (ΔF, Hz): mas chica = tracto vocal
  /// mas largo (laringe/faringe mas grandes, voz mas grave/oscura).
  final double? formantDispersionHz;

  /// Ventanas de vocal estable usadas para formantes/armonicos.
  final int formantFrameCount;

  /// Relacion señal/ruido estimada (dB): voz vs. pausas.
  final double? snrDb;

  /// 0-1: cuanto confiar en esta muestra (duracion, ruido, vocales).
  final double quality;
  final List<SpeechIssue> issues;

  /// Largo estimado del tracto vocal (cm).
  double? get tractLengthCm => formantDispersionHz == null ? null : vocalTractLengthCm(formantDispersionHz!);

  /// true si alcanza para dar un resultado (aunque sea con poca confianza).
  bool get isUsable => !issues.contains(SpeechIssue.tooShort);
}

/// Datos de una ventana de analisis.
class _Frame {
  _Frame(this.start, this.rms, this.zcr);
  final int start;
  final double rms;
  final double zcr;
  double? rawF0;
  double clarity = 0;

  /// F0 final (corregido de octava, suavizado). Null = sin voz.
  double? f0;
}

/// Analiza una grabacion de habla (varios segundos, "Decí esta frase con
/// tu voz normal") en ventanas solapadas:
///
/// 1. Actividad: energia sobre el piso de ruido; consonantes sordas (s, f,
///    j) se descartan por su tasa de cruces por cero.
/// 2. F0 con [PitchDetector] solo en ventanas periodicas (claridad alta).
/// 3. Errores de octava: busqueda de camino minimo (Viterbi) entre f/2, f y
///    2f, premiando la continuidad con la ventana anterior y la cercania a
///    la mediana; luego se descartan valores aislados y se suaviza con
///    mediana de 5.
/// 4. Estadisticos robustos: mediana y percentiles 10-90.
/// 5. Formantes (LPC) y armonicos solo en vocales ESTABLES (tono parejo,
///    energia alta), agregados por mediana. De F1-F3 se estima ΔF / largo
///    del tracto vocal.
///
/// Es una ESTIMACION PRELIMINAR: se refina despues con la prueba de rango
/// cantado.
class VoiceAnalyzer {
  /// Correccion del sesgo del LPC al medir ΔF (ver _measureTimbre).
  static const dispersionCalibration = 1 / 0.958;

  VoiceAnalyzer({
    PitchDetector? pitchDetector,
    FormantAnalyzer? formantAnalyzer,
    HarmonicAnalyzer? harmonicAnalyzer,
    this.windowSize = 2048,
  }) : _pitchDetector = pitchDetector ?? PitchDetector(threshold: 0.2, minFrequencyHz: 60, maxFrequencyHz: 520),
       // Ancho de banda amplio: F4 suele salir ancho (es debil); cada formante
       // se filtra despues con su propio limite (ver _validFormants).
       _formantAnalyzer = formantAnalyzer ?? FormantAnalyzer(maxBandwidthHz: 1100),
       _harmonicAnalyzer = harmonicAnalyzer ?? HarmonicAnalyzer();

  /// RMS minimo (audio normalizado a [-1, 1]) para considerar que una
  /// ventana tiene sonido y no silencio digital.
  static const minActiveRms = 0.003;

  /// Voz util minima para dar un resultado.
  static const minVoicedSeconds = 1.5;

  /// Voz util con la que el resultado ya es confiable.
  static const targetVoicedSeconds = 3.5;

  /// Claridad (1 - YIN) minima para aceptar un tono.
  static const minClarity = 0.6;

  /// Tasa de cruces por cero por encima de la cual la ventana es una
  /// consonante sorda o ruido (la voz sonora esta dominada por graves).
  static const maxVoicedZcr = 0.18;

  final PitchDetector _pitchDetector;
  final FormantAnalyzer _formantAnalyzer;
  final HarmonicAnalyzer _harmonicAnalyzer;
  final int windowSize;

  int get _hop => windowSize ~/ 4;

  /// [buffer]: la frase hablada (de ahi sale el tono al hablar).
  /// [sustainedVowel]: opcional, una "aaa" sostenida; solo aporta ventanas
  /// para formantes y armonicos (con la vocal quieta se miden mejor).
  SpeechAnalysisResult? analyze(Float32List buffer, int sampleRate, {Float32List? sustainedVowel}) {
    if (buffer.length < windowSize) return null;

    final frames = _frames(buffer);
    final levels = [for (final f in frames) f.rms]..sort();
    final peak = _percentileSorted(levels, 0.95);
    if (levels.last < minActiveRms) return null;
    final noiseFloor = _percentileSorted(levels, 0.1);
    // Umbral de actividad: sobre el piso de ruido, pero nunca tan alto que
    // deje afuera una voz pareja (si todo es voz, el "piso" es la voz).
    final gate = math.max(minActiveRms, math.min(peak * 0.3, math.max(peak * 0.08, noiseFloor * 2)));

    var activeCount = 0;
    for (final f in frames) {
      if (f.rms < gate) continue;
      activeCount++;
      _detectPitch(f, buffer, sampleRate);
    }
    if (activeCount == 0) return null;
    _trackF0(frames);

    final voiced = [
      for (final f in frames)
        if (f.f0 != null) f,
    ];
    if (voiced.isEmpty) return null;

    final f0s = [for (final f in voiced) f.f0!]..sort();
    final median = _percentileSorted(f0s, 0.5);
    final logMean = f0s.map(math.log).reduce((a, b) => a + b) / f0s.length;
    final meanHz = math.exp(logMean);
    final cents = f0s.map((f) => 1200 * math.log(f / meanHz) / math.ln2);
    final variance = cents.map((c) => c * c).reduce((a, b) => a + b) / f0s.length;

    // Vocales estables para formantes/armonicos.
    final stable = <(Float32List, _Frame)>[for (final f in _stableFrames(frames, peak)) (buffer, f)];
    if (sustainedVowel != null && sustainedVowel.length >= windowSize) {
      final vFrames = _frames(sustainedVowel);
      final vLevels = [for (final f in vFrames) f.rms]..sort();
      final vPeak = _percentileSorted(vLevels, 0.95);
      for (final f in vFrames) {
        if (f.rms >= math.max(minActiveRms, vPeak * 0.15)) _detectPitch(f, sustainedVowel, sampleRate);
      }
      _trackF0(vFrames);
      for (final f in _stableFrames(vFrames, vPeak)) {
        stable.add((sustainedVowel, f));
      }
    }
    final timbre = _measureTimbre(stable, sampleRate);

    final voicedSeconds = voiced.length * _hop / sampleRate;
    final snrDb = noiseFloor <= 1e-5 ? 60.0 : 20 * math.log(peak / noiseFloor) / math.ln10;
    final clarities = [for (final f in voiced) f.clarity]..sort();
    final medianClarity = _percentileSorted(clarities, 0.5);
    var clipped = 0;
    for (final s in buffer) {
      if (s.abs() >= 0.985) clipped++;
    }
    final corrections = voiced.where((f) => (f.f0! / f.rawF0! - 1).abs() > 0.3).length;
    final p10 = _percentileSorted(f0s, 0.1);
    final p90 = _percentileSorted(f0s, 0.9);

    final issues = <SpeechIssue>[
      if (voicedSeconds < minVoicedSeconds) SpeechIssue.tooShort,
      if (peak < 0.01) SpeechIssue.tooQuiet,
      if ((snrDb < 12 && medianClarity < 0.85) || medianClarity < 0.7) SpeechIssue.noisy,
      if (clipped > buffer.length * 0.002) SpeechIssue.clipping,
      if (corrections > voiced.length * 0.25 || 12 * math.log(p90 / p10) / math.ln2 > 14) SpeechIssue.unstablePitch,
      if (timbre.frames < 8) SpeechIssue.fewVowels,
      if (_halvesDriftSemitones(voiced) > 3.5) SpeechIssue.inconsistentVoice,
    ];

    final quality =
        (0.45 * (voicedSeconds / targetVoicedSeconds).clamp(0.0, 1.0) +
            0.2 * ((snrDb - 8) / 17).clamp(0.0, 1.0) +
            0.15 * ((medianClarity - 0.6) / 0.3).clamp(0.0, 1.0) +
            0.2 * (timbre.frames / 30).clamp(0.0, 1.0)) *
        (issues.contains(SpeechIssue.unstablePitch) ? 0.8 : 1.0) *
        (issues.contains(SpeechIssue.clipping) ? 0.9 : 1.0);

    return SpeechAnalysisResult(
      meanFrequencyHz: meanHz,
      stabilityCents: math.sqrt(variance),
      voicedFraction: voiced.length / activeCount,
      voicedWindowCount: voiced.length,
      voicedSeconds: voicedSeconds,
      formant1Hz: timbre.f1,
      formant2Hz: timbre.f2,
      formant3Hz: timbre.f3,
      formantDispersionHz: timbre.dispersion,
      formantFrameCount: timbre.frames,
      medianFrequencyHz: median,
      lowFrequencyHz: p10,
      highFrequencyHz: p90,
      snrDb: snrDb,
      quality: quality.clamp(0.0, 1.0),
      issues: issues,
      timbre: timbre.profile,
    );
  }

  List<_Frame> _frames(Float32List buffer) {
    final out = <_Frame>[];
    for (var start = 0; start + windowSize <= buffer.length; start += _hop) {
      var sumSquares = 0.0;
      var crossings = 0;
      var prev = buffer[start];
      for (var i = start; i < start + windowSize; i++) {
        final s = buffer[i];
        sumSquares += s * s;
        if ((s >= 0) != (prev >= 0)) crossings++;
        prev = s;
      }
      out.add(_Frame(start, math.sqrt(sumSquares / windowSize), crossings / windowSize));
    }
    return out;
  }

  void _detectPitch(_Frame f, Float32List buffer, int sampleRate) {
    if (f.zcr > maxVoicedZcr) return;
    final window = Float32List.sublistView(buffer, f.start, f.start + windowSize);
    final pitch = _pitchDetector.detect(window, sampleRate);
    if (pitch == null || pitch.clarity < minClarity) return;
    f.rawF0 = pitch.frequencyHz;
    f.clarity = pitch.clarity;
  }

  /// Corrige octavas (Viterbi sobre f/2, f, 2f), descarta valores sueltos
  /// y suaviza. Deja el resultado en [_Frame.f0].
  void _trackF0(List<_Frame> frames) {
    final idx = [
      for (var i = 0; i < frames.length; i++)
        if (frames[i].rawF0 != null) i,
    ];
    if (idx.isEmpty) return;

    double st(double hz) => 12 * math.log(hz) / math.ln2;
    // Referencia: mediana de las ventanas mas claras.
    final clear = [
      for (final i in idx)
        if (frames[i].clarity >= 0.85) st(frames[i].rawF0!),
    ]..sort();
    final all = [for (final i in idx) st(frames[i].rawF0!)]..sort();
    final ref = clear.length >= 5 ? _percentileSorted(clear, 0.5) : _percentileSorted(all, 0.5);

    const factors = [0.5, 1.0, 2.0];
    const refWeight = 0.5, contWeight = 1.0, octavePenalty = 3.0;
    final n = idx.length;
    final cost = List.generate(n, (_) => List<double>.filled(3, double.infinity));
    final back = List.generate(n, (_) => List<int>.filled(3, 1));
    for (var k = 0; k < n; k++) {
      final raw = frames[idx[k]].rawF0!;
      for (var s = 0; s < 3; s++) {
        final hz = raw * factors[s];
        if (hz < 50 || hz > 700) continue;
        final local = refWeight * math.min(12, (st(hz) - ref).abs()) + (s == 1 ? 0 : octavePenalty);
        if (k == 0 || idx[k] - idx[k - 1] > 3) {
          // Arranca un tramo nuevo: sin costo de continuidad.
          var best = 0.0;
          if (k > 0) best = cost[k - 1].reduce(math.min);
          cost[k][s] = best + local;
          back[k][s] = k > 0 ? cost[k - 1].indexOf(best) : 1;
          continue;
        }
        final prevRaw = frames[idx[k - 1]].rawF0!;
        for (var p = 0; p < 3; p++) {
          if (cost[k - 1][p].isInfinite) continue;
          final jump = (st(hz) - st(prevRaw * factors[p])).abs();
          final c = cost[k - 1][p] + local + contWeight * math.min(12, jump);
          if (c < cost[k][s]) {
            cost[k][s] = c;
            back[k][s] = p;
          }
        }
      }
    }
    var s = cost[n - 1].indexOf(cost[n - 1].reduce(math.min));
    final chosen = List<double>.filled(n, 0);
    for (var k = n - 1; k >= 0; k--) {
      chosen[k] = frames[idx[k]].rawF0! * factors[s];
      s = back[k][s];
    }

    // Fuera de ±10 semitonos de la mediana: casi seguro error (o un grito).
    final sortedChosen = [for (final c in chosen) st(c)]..sort();
    final center = _percentileSorted(sortedChosen, 0.5);
    final keep = <int, double>{};
    for (var k = 0; k < n; k++) {
      if ((st(chosen[k]) - center).abs() <= 10) keep[idx[k]] = chosen[k];
    }

    // Solo tramos de al menos 3 ventanas seguidas (~35 ms): un acierto
    // aislado en medio de consonantes suele ser ruido.
    final runs = <List<int>>[];
    for (final i in keep.keys) {
      if (runs.isNotEmpty && i - runs.last.last == 1) {
        runs.last.add(i);
      } else {
        runs.add([i]);
      }
    }
    for (final run in runs) {
      if (run.length < 3) continue;
      for (var r = 0; r < run.length; r++) {
        final neighborhood = [for (var q = math.max(0, r - 2); q <= math.min(run.length - 1, r + 2); q++) keep[run[q]]!]
          ..sort();
        frames[run[r]].f0 = neighborhood[neighborhood.length ~/ 2];
      }
    }
  }

  /// Diferencia (semitonos) entre el tono mediano de la primera y la
  /// segunda mitad de la voz. Una voz natural se mantiene; una impostada
  /// suele volver de a poco a su tono real.
  static double _halvesDriftSemitones(List<_Frame> voiced) {
    if (voiced.length < 24) return 0;
    double median(Iterable<_Frame> fs) {
      final v = [for (final f in fs) f.f0!]..sort();
      return v[v.length ~/ 2];
    }

    final half = voiced.length ~/ 2;
    final a = median(voiced.take(half));
    final b = median(voiced.skip(half));
    return (12 * math.log(a / b) / math.ln2).abs();
  }

  /// Ventanas de vocal estable: con tono claro, energia alta y el tono de
  /// las vecinas parejo (no transiciones entre fonemas).
  List<_Frame> _stableFrames(List<_Frame> frames, double peak) {
    final out = <_Frame>[];
    for (var i = 1; i < frames.length - 1; i++) {
      final f = frames[i];
      final a = frames[i - 1].f0, b = frames[i + 1].f0;
      if (f.f0 == null || a == null || b == null) continue;
      if (f.clarity < 0.8 || f.rms < peak * 0.2) continue;
      final da = 12 * math.log(f.f0! / a) / math.ln2;
      final db = 12 * math.log(b / f.f0!) / math.ln2;
      if (da.abs() > 1 || db.abs() > 1) continue;
      out.add(f);
    }
    return out;
  }

  ({double? f1, double? f2, double? f3, double? dispersion, int frames, HarmonicProfile? profile}) _measureTimbre(
    List<(Float32List, _Frame)> stable,
    int sampleRate,
  ) {
    // Limita el costo: como mucho ~160 ventanas repartidas en la grabacion.
    final step = math.max(1, stable.length ~/ 160);
    final lpcLength = (0.025 * sampleRate).round();
    final f1s = <double>[], f2s = <double>[], f3s = <double>[], dispersions = <double>[];
    final profiles = <HarmonicProfile>[];
    var used = 0;
    for (var k = 0; k < stable.length; k += step) {
      final (buffer, f) = stable[k];
      final f0 = f.f0!;
      final window = Float32List.sublistView(buffer, f.start, f.start + windowSize);
      final int offset = f.start + math.max<int>(0, (windowSize - lpcLength) ~/ 2);
      final lpcFrame = Float32List.sublistView(buffer, offset, math.min(buffer.length, offset + lpcLength));
      final est = _formantAnalyzer.analyzeFrame(lpcFrame, sampleRate);
      final formants = est == null ? null : _validFormants(est, f0);

      final profile = _harmonicAnalyzer.analyzeFrame(
        window,
        sampleRate,
        f0,
        formantsHz: formants == null ? null : [formants.$1[0], formants.$1[1]],
        bandwidthsHz: formants == null ? null : [formants.$2[0], formants.$2[1]],
      );
      if (profile != null) profiles.add(profile);
      if (formants == null) continue;
      used++;
      f1s.add(formants.$1[0]);
      f2s.add(formants.$1[1]);
      if (formants.$1.length >= 3) {
        f3s.add(formants.$1[2]);
        final d = formantDispersion(formants.$1);
        if (d != null) dispersions.add(d);
      }
    }
    double? med(List<double> v) {
      if (v.isEmpty) return null;
      v.sort();
      return _percentileSorted(v, 0.5);
    }

    return (
      f1: med(f1s),
      f2: med(f2s),
      f3: f3s.length >= 3 ? med(f3s) : null,
      // El LPC mide ΔF ~4% bajo (medido con voces sinteticas de tracto
      // conocido, 14,5-18,5 cm): se corrige para que el largo del tracto
      // salga real y no corra a todos una familia hacia abajo.
      dispersion: dispersions.length >= 3 ? med(dispersions)! * dispersionCalibration : null,
      frames: used,
      profile: HarmonicProfile.aggregate(profiles),
    );
  }

  /// Asigna F1..F4 a las resonancias con rangos foneticos plausibles y
  /// descarta frames donde el LPC "engancho" un armonico (F1 ≈ F0).
  (List<double>, List<double>)? _validFormants(FormantEstimate est, double f0) {
    const ranges = [(200.0, 1100.0), (550.0, 3000.0), (1500.0, 4000.0), (2700.0, 5000.0)];
    const maxBandwidths = [450.0, 450.0, 650.0, 1100.0];
    final freqs = <double>[], bws = <double>[];
    for (var i = 0; i < est.frequenciesHz.length && freqs.length < 4; i++) {
      final hz = est.frequenciesHz[i];
      final bw = est.bandwidth(i) ?? 150;
      final (lo, hi) = ranges[freqs.length];
      if (hz < lo) continue;
      if (hz > hi) {
        if (freqs.length < 2) return null;
        break;
      }
      if (freqs.isNotEmpty && hz - freqs.last < 200) continue;
      if (bw > maxBandwidths[freqs.length]) continue;
      if (freqs.isEmpty && hz < f0 * 1.2) continue;
      freqs.add(hz);
      bws.add(bw);
    }
    if (freqs.length < 2) return null;
    return (freqs, bws);
  }

  /// Corrige los errores de octava tipicos de YIN (detecta la mitad o el
  /// doble de la fundamental) y descarta picos sueltos: toma como
  /// referencia la mediana de las ventanas mas claras, lleva a su octava
  /// las mediciones que caen justo una octava arriba/abajo y descarta lo
  /// que queda a mas de 7 semitonos.
  static List<double> foldOctaveErrors(List<double> frequencies, [List<double>? clarities]) {
    if (frequencies.length < 3) return frequencies;
    var reference = frequencies;
    if (clarities != null && clarities.length == frequencies.length) {
      final clear = [
        for (var i = 0; i < frequencies.length; i++)
          if (clarities[i] >= 0.8) frequencies[i],
      ];
      if (clear.length >= 3) reference = clear;
    }
    final sorted = List<double>.from(reference)..sort();
    final median = sorted[sorted.length ~/ 2];
    final out = <double>[];
    for (final f in frequencies) {
      var value = f;
      final st = 12 * math.log(value / median) / math.ln2;
      if ((st - 12).abs() <= 1.5) {
        value /= 2;
      } else if ((st + 12).abs() <= 1.5) {
        value *= 2;
      }
      final corrected = 12 * math.log(value / median) / math.ln2;
      if (corrected.abs() <= 7) out.add(value);
    }
    return out.length >= 3 ? out : frequencies;
  }
}

/// Percentil (0-1) con interpolacion lineal de una lista YA ordenada.
double _percentileSorted(List<double> sorted, double q) {
  if (sorted.length == 1) return sorted.first;
  final pos = q * (sorted.length - 1);
  final lo = pos.floor();
  final hi = math.min(sorted.length - 1, lo + 1);
  return sorted[lo] + (sorted[hi] - sorted[lo]) * (pos - lo);
}
