import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';

/// Lector WAV minimo (PCM 16/24/32 bits o float 32, mezcla a mono).
(Float32List, int)? readWav(String path) {
  final b = File(path).readAsBytesSync();
  final d = ByteData.sublistView(b);
  if (b.length < 44 || String.fromCharCodes(b.sublist(0, 4)) != 'RIFF') return null;
  var p = 12;
  int? channels, rate, bits, fmt;
  while (p + 8 <= b.length) {
    final id = String.fromCharCodes(b.sublist(p, p + 4));
    final size = d.getUint32(p + 4, Endian.little);
    final body = p + 8;
    if (id == 'fmt ') {
      fmt = d.getUint16(body, Endian.little);
      channels = d.getUint16(body + 2, Endian.little);
      rate = d.getUint32(body + 4, Endian.little);
      bits = d.getUint16(body + 14, Endian.little);
    } else if (id == 'data' && channels != null && rate != null && bits != null) {
      final bytesPer = bits ~/ 8;
      final frames = math.min(size, b.length - body) ~/ (bytesPer * channels);
      final out = Float32List(frames);
      for (var i = 0; i < frames; i++) {
        var sum = 0.0;
        for (var c = 0; c < channels; c++) {
          final o = body + (i * channels + c) * bytesPer;
          double v;
          if (fmt == 3 && bits == 32) {
            v = d.getFloat32(o, Endian.little);
          } else if (bits == 16) {
            v = d.getInt16(o, Endian.little) / 32768;
          } else if (bits == 24) {
            var x = b[o] | (b[o + 1] << 8) | (b[o + 2] << 16);
            if (x & 0x800000 != 0) x -= 0x1000000;
            v = x / 8388608;
          } else {
            v = d.getInt32(o, Endian.little) / 2147483648;
          }
          sum += v;
        }
        out[i] = sum / channels;
      }
      return (out, rate);
    }
    p = body + size + (size.isOdd ? 1 : 0);
  }
  return null;
}

/// Notas sostenidas (como en la prueba de rango): tramos de >= 300 ms con
/// el tono estable (a menos de 40 cents de su mediana), con su timbre.
List<SungNote> heldNotes(Float32List audio, int sr) {
  const window = 4096;
  const hop = 1024;
  final det = PitchDetector(threshold: 0.2, minFrequencyHz: 58, maxFrequencyHz: 1500, lowPassHz: 3500);
  final harm = HarmonicAnalyzer();
  final frames = <(double, HarmonicProfile?)?>[];
  var peak = 0.0;
  for (var s = 0; s + window <= audio.length; s += hop) {
    var sum = 0.0;
    for (var i = s; i < s + window; i++) {
      sum += audio[i] * audio[i];
    }
    peak = math.max(peak, math.sqrt(sum / window));
  }
  for (var s = 0; s + window <= audio.length; s += hop) {
    final buf = Float32List.sublistView(audio, s, s + window);
    var sum = 0.0;
    for (final x in buf) {
      sum += x * x;
    }
    if (math.sqrt(sum / window) < peak * 0.08) {
      frames.add(null);
      continue;
    }
    final r = det.detect(buf, sr);
    if (r == null || r.clarity < 0.6) {
      frames.add(null);
      continue;
    }
    final midi = 69 + 12 * math.log(r.frequencyHz / 440) / math.ln2;
    frames.add((midi, harm.analyzeFrame(buf, sr, r.frequencyHz)));
  }
  final minLen = (0.3 * sr / hop).ceil();
  final out = <SungNote>[];
  var i = 0;
  while (i < frames.length) {
    final f = frames[i];
    if (f == null) {
      i++;
      continue;
    }
    var j = i;
    final run = <(double, HarmonicProfile?)>[];
    while (j < frames.length && frames[j] != null && (frames[j]!.$1 - f.$1).abs() < 0.6) {
      run.add(frames[j]!);
      j++;
    }
    if (run.length >= minLen) {
      final ms = [for (final r in run) r.$1]..sort();
      final med = ms[ms.length ~/ 2];
      final dev = run.map((r) => ((r.$1 - med) * 100).abs()).reduce((a, b) => a + b) / run.length;
      final profs = [for (final r in run) if (r.$2 != null) r.$2!];
      out.add(SungNote(
        midi: med.round(),
        accuracy: (100 - ((med - med.round()).abs() * 100) * 1.5).clamp(0.0, 100.0),
        stability: (100 - dev * 2).clamp(0.0, 100.0),
        timbre: HarmonicProfile.aggregate(profs),
      ));
    }
    i = j > i ? j : i + 1;
  }
  return out;
}
