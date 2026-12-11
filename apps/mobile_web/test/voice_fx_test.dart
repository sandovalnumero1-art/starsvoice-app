import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/voice_fx.dart';

Uint8List _pcm(List<double> samples) {
  final out = Uint8List(samples.length * 2);
  final data = ByteData.sublistView(out);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(i * 2, (samples[i] * 32767).round(), Endian.little);
  }
  return out;
}

List<double> _read(Uint8List pcm) {
  final data = ByteData.sublistView(pcm);
  return [for (var i = 0; i < pcm.length ~/ 2; i++) data.getInt16(i * 2, Endian.little) / 32768];
}

void main() {
  test('natural deja la voz intacta', () {
    final input = _pcm([for (var i = 0; i < 1000; i++) 0.3 * math.sin(i * 0.05)]);
    expect(VoiceFxProcessor(VoiceEffect.natural).process(input), same(input));
  });

  test('estudio nunca satura aunque la voz entre muy fuerte', () {
    final fx = VoiceFxProcessor(VoiceEffect.estudio);
    final loud = _read(
      fx.process(_pcm([for (var i = 0; i < 44100; i++) 0.98 * math.sin(2 * math.pi * 220 * i / 44100)])),
    );
    expect(loud.map((v) => v.abs()).reduce(math.max), lessThan(0.999));
  });

  double rms(List<double> v) => math.sqrt(v.map((s) => s * s).reduce((a, b) => a + b) / v.length);
  List<double> tone(double amp, int n) => [for (var i = 0; i < n; i++) amp * math.sin(2 * math.pi * 220 * i / 44100)];
  final piano = {
    60: Float32List.fromList([for (var i = 0; i < 44100; i++) 0.3 * math.sin(2 * math.pi * 261.6 * i / 44100)]),
  };

  test('la mezcla nunca pasa de -1 dB aunque voz y piano entren a fondo', () {
    final mixer = VideoMixer(VoiceEffect.hall)
      ..addPianoSamples(piano)
      ..voiceActive = true;
    var peak = 0.0;
    for (var block = 0; block < 40; block++) {
      if (block % 5 == 0) mixer.playNote(60);
      final out = _read(mixer.process(_pcm(tone(0.99, 2048))));
      peak = math.max(peak, out.map((v) => v.abs()).reduce(math.max));
    }
    expect(peak, lessThan(0.9));
  });

  test('una voz lejana (bajita) queda al mismo nivel que una cercana', () {
    double level(double amp) {
      final mixer = VideoMixer(VoiceEffect.estudio)..voiceActive = true;
      List<double> out = [];
      for (var block = 0; block < 60; block++) {
        out = _read(mixer.process(_pcm(tone(amp, 2048))));
      }
      return rms(out);
    }

    final far = level(0.03);
    final near = level(0.4);
    // 22 dB de diferencia en el microfono -> menos de 6 dB en el video.
    expect(20 * math.log(near / far) / math.ln10, lessThan(6));
  });

  test('el piano suena en el video y queda debajo de la voz', () {
    final mixer = VideoMixer(VoiceEffect.estudio)..addPianoSamples(piano);
    mixer.playNote(60);
    final pianoOnly = <double>[];
    for (var block = 0; block < 10; block++) {
      pianoOnly.addAll(_read(mixer.process(_pcm(List.filled(2048, 0.0)))));
    }
    expect(rms(pianoOnly), greaterThan(0.02));

    final voiceMixer = VideoMixer(VoiceEffect.estudio)..voiceActive = true;
    List<double> voiceOnly = [];
    for (var block = 0; block < 60; block++) {
      voiceOnly = _read(voiceMixer.process(_pcm(tone(0.2, 2048))));
    }
    expect(rms(voiceOnly), greaterThan(rms(pianoOnly) * 1.5));
  });

  test('mide la demora del parlante al microfono con las notas de la cuenta', () {
    const sr = 44100;
    const latencyUs = 280000;
    final meter = LatencyMeter(sr);
    final notes = [500000, 1300000, 2100000];
    for (final n in notes) {
      meter.addNote(atUs: n);
    }
    final rnd = math.Random(3);
    // 3,4 s de microfono en bloques de 2048: ruido + cada nota que vuelve 280 ms despues.
    for (var start = 0; start < sr * 3.4; start += 2048) {
      final chunk = Float32List(2048);
      for (var i = 0; i < chunk.length; i++) {
        final t = (start + i) / sr * 1e6;
        var v = (rnd.nextDouble() - 0.5) * 0.004;
        for (final n in notes) {
          final since = (t - n - latencyUs) / 1e6;
          if (since >= 0 && since < 0.6) v += 0.2 * math.exp(-since * 6) * math.sin(2 * math.pi * 523 * since);
        }
        chunk[i] = v;
      }
      meter.addAudio(chunk, endUs: ((start + 2048) / sr * 1e6).round());
    }
    final measured = meter.estimateUs();
    expect(measured, isNotNull);
    expect((measured! - latencyUs).abs(), lessThanOrEqualTo(20000));
  });

  test('sin piano en el microfono (auriculares) no inventa una demora', () {
    final meter = LatencyMeter(44100)
      ..addNote(atUs: 500000)
      ..addNote(atUs: 1300000);
    final rnd = math.Random(5);
    for (var start = 0; start < 44100 * 2.6; start += 2048) {
      final chunk = Float32List.fromList([for (var i = 0; i < 2048; i++) (rnd.nextDouble() - 0.5) * 0.003]);
      meter.addAudio(chunk, endUs: ((start + 2048) / 44100 * 1e6).round());
    }
    expect(meter.estimateUs(), isNull);
  });

  test('la mezcla estereo sale intercalada y con sala a los costados', () {
    final mixer = VideoMixer(VoiceEffect.hall, channels: 2)..voiceActive = true;
    var out = <double>[];
    for (var block = 0; block < 30; block++) {
      out = _read(mixer.process(_pcm(tone(0.3, 2048))));
    }
    expect(out.length, 4096);
    final left = [for (var i = 0; i < out.length; i += 2) out[i]];
    final right = [for (var i = 1; i < out.length; i += 2) out[i]];
    var diff = 0.0;
    for (var i = 0; i < left.length; i++) {
      diff += (left[i] - right[i]).abs();
    }
    expect(diff / left.length, greaterThan(0.001));
    expect(out.map((v) => v.abs()).reduce(math.max), lessThan(0.9));
  });

  test('la reverb deja una cola despues de que la voz termina', () {
    final fx = VoiceFxProcessor(VoiceEffect.hall);
    fx.process(_pcm([for (var i = 0; i < 22050; i++) 0.4 * math.sin(2 * math.pi * 220 * i / 44100)]));
    final tail = _read(fx.process(_pcm(List.filled(8820, 0.0))));
    final energy = tail.map((v) => v * v).reduce((a, b) => a + b) / tail.length;
    expect(energy, greaterThan(1e-5));
  });
}
