import 'dart:math' as math;
import 'dart:typed_data';

import 'harmonic_analyzer.dart';
import 'pitch_detector.dart';
import 'voice_classifier.dart';

/// Resultado de la "sirena" (deslizar la voz de grave a agudo en "u").
class SirenAnalysis {
  const SirenAnalysis({
    required this.lowMidi,
    required this.highMidi,
    required this.notes,
    this.passaggio,
    this.breakStrength = 0,
  });

  /// Extremos de lo que se canto (percentiles 5 y 95, sin picos sueltos).
  final int lowMidi;
  final int highMidi;

  /// Una nota por semitono recorrido, con el timbre medido en ella.
  final List<SungNote> notes;

  /// Donde cambia el registro al subir (salto de tono o cambio brusco de
  /// la forma de la voz). Null si no se noto un cambio claro.
  final int? passaggio;

  /// Que tan marcado fue el cambio (0 = nada, >2 = muy claro).
  final double breakStrength;
}

class _F {
  _F(this.midi, this.h1h2, this.harmonics, this.profile);
  double midi;
  final double h1h2;
  final int harmonics;
  final HarmonicProfile profile;
}

/// Analiza una sirena grabada. Todo se compara DENTRO de la misma
/// grabacion (la voz contra si misma), asi el microfono de cada celular
/// no cambia el resultado.
SirenAnalysis? analyzeSiren(Float32List audio, int sampleRate) {
  var window = 1024;
  while (window < sampleRate * 0.085) {
    window <<= 1;
  }
  final hop = window ~/ 4;
  if (audio.length < window * 4) return null;
  final detector = PitchDetector(threshold: 0.2, minFrequencyHz: 58, maxFrequencyHz: 1500, lowPassHz: 3500);
  final harmonics = HarmonicAnalyzer();

  // Nivel de cada ventana para descartar silencios.
  final rmsList = <double>[];
  for (var s = 0; s + window <= audio.length; s += hop) {
    var sum = 0.0;
    for (var i = s; i < s + window; i++) {
      sum += audio[i] * audio[i];
    }
    rmsList.add(math.sqrt(sum / window));
  }
  final sortedRms = List<double>.from(rmsList)..sort();
  final peak = sortedRms[(sortedRms.length * 0.95).floor().clamp(0, sortedRms.length - 1)];
  final gate = math.max(0.003, peak * 0.1);

  final frames = <_F>[];
  for (var k = 0; k < rmsList.length; k++) {
    if (rmsList[k] < gate) continue;
    final start = k * hop;
    final buf = Float32List.sublistView(audio, start, start + window);
    final p = detector.detect(buf, sampleRate);
    if (p == null || p.clarity < 0.6) continue;
    final midi = 69 + 12 * math.log(p.frequencyHz / 440) / math.ln2;
    final prof = harmonics.analyzeFrame(buf, sampleRate, p.frequencyHz);
    if (prof == null) continue;
    frames.add(_F(midi, prof.h1h2Db.clamp(-10.0, 30.0), prof.strongHarmonics, prof));
  }
  if (frames.length < 20) return null;

  // Errores de octava sueltos: se llevan a la octava de sus vecinos.
  for (var i = 2; i < frames.length - 2; i++) {
    final around = [frames[i - 2].midi, frames[i - 1].midi, frames[i + 1].midi, frames[i + 2].midi]..sort();
    final ref = (around[1] + around[2]) / 2;
    final d = frames[i].midi - ref;
    if ((d - 12).abs() < 1.5) frames[i].midi -= 12;
    if ((d + 12).abs() < 1.5) frames[i].midi += 12;
  }

  final midis = [for (final f in frames) f.midi]..sort();
  double pct(double q) => midis[(q * (midis.length - 1)).round()];
  final low = pct(0.05).round();
  final high = pct(0.95).round();
  if (high - low < 7) return null;

  // Tramo de subida: del punto mas grave (en la primera mitad larga) al
  // mas agudo que viene despues.
  var iLow = 0;
  for (var i = 0; i < frames.length * 0.7; i++) {
    if (frames[i].midi < frames[iLow].midi) iLow = i;
  }
  var iHigh = iLow;
  for (var i = iLow; i < frames.length; i++) {
    if (frames[i].midi > frames[iHigh].midi) iHigh = i;
  }
  int? passaggio;
  var best = 0.0;
  if (iHigh - iLow >= 16) {
    final up = frames.sublist(iLow, iHigh + 1);
    // H1-H2 suavizado (mediana de 5).
    final h = <double>[];
    for (var i = 0; i < up.length; i++) {
      final w = [for (var j = math.max(0, i - 2); j <= math.min(up.length - 1, i + 2); j++) up[j].h1h2]..sort();
      h.add(w[w.length ~/ 2]);
    }
    const win = 6;
    final span = up.last.midi - up.first.midi;
    for (var i = win; i < up.length - win; i++) {
      final m = up[i].midi;
      // Solo en la zona media de lo recorrido (no en los extremos).
      if (m < up.first.midi + span * 0.2 || m > up.first.midi + span * 0.88) continue;
      double mean(int a, int b) {
        var s = 0.0;
        for (var j = a; j < b; j++) {
          s += h[j];
        }
        return s / (b - a);
      }

      final before = mean(i - win, i);
      final after = mean(i + 1, i + 1 + win);
      var spread = 0.0;
      for (var j = i - win; j < i + 1 + win; j++) {
        spread += (h[j] - (before + after) / 2).abs();
      }
      spread /= 2 * win + 1;
      // Cambio de la forma de la voz (pecho -> cabeza sube H1-H2)...
      final timbreJump = (after - before) / (spread + 2);
      // ...y salto brusco de tono (el "quiebre"), mas fuerte que deslizar.
      final pitchJump = math.max(0.0, (up[i + 1].midi - up[i].midi).abs() - 0.8);
      final score = math.max(0.0, timbreJump) + pitchJump * 1.5;
      if (score > best) {
        best = score;
        passaggio = m.round();
      }
    }
    if (best < 1.0) passaggio = null;
  }

  // Una nota por semitono con el timbre promedio de sus ventanas.
  final byMidi = <int, List<HarmonicProfile>>{};
  for (final f in frames) {
    final m = f.midi.round();
    if (m < low || m > high) continue;
    byMidi.putIfAbsent(m, () => []).add(f.profile);
  }
  final notes = [
    for (final e in byMidi.entries)
      if (e.value.length >= 2)
        SungNote(midi: e.key, accuracy: 80, stability: 75, timbre: HarmonicProfile.aggregate(e.value)),
  ]..sort((a, b) => a.midi.compareTo(b.midi));

  return SirenAnalysis(lowMidi: low, highMidi: high, notes: notes, passaggio: passaggio, breakStrength: best);
}

/// Una frase cantada en un tono, para medir la tesitura.
class TessituraTrial {
  const TessituraTrial({required this.root, required this.inTune, required this.stability, required this.loudness});

  /// Nota mas grave de la frase (la frase va de root a root + 4).
  final int root;

  /// 0-1: fraccion del tiempo afinado (a menos de medio semitono).
  final double inTune;

  /// 0-1: que tan firme (poca oscilacion).
  final double stability;

  /// Volumen medio (RMS) — se compara entre frases de la misma persona.
  final double loudness;
}

/// Comodidad de cada frase (0-1): afinacion y firmeza. El volumen NO
/// cuenta: al subir uno canta naturalmente mas fuerte, y eso corria la
/// tesitura hacia arriba (a un baritono le daba tenor).
List<double> tessituraComfort(List<TessituraTrial> trials) => [
  for (final t in trials) 0.6 * t.inTune + 0.4 * t.stability,
];

/// Tesitura: las frases donde la voz estuvo casi tan comoda como en la
/// mejor (>= 88%). Null si ninguna se pudo cantar.
NoteSpan? estimateTessitura(List<TessituraTrial> trials) {
  if (trials.isEmpty) return null;
  final comfort = tessituraComfort(trials);
  final best = comfort.reduce(math.max);
  if (best < 0.3) return null;
  final ok = [
    for (var i = 0; i < trials.length; i++)
      if (comfort[i] >= best * 0.88) trials[i].root,
  ];
  return NoteSpan(ok.reduce(math.min), ok.reduce(math.max) + 4);
}
