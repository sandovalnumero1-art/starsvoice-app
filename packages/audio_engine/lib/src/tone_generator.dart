import 'dart:math' as math;
import 'dart:typed_data';

/// Genera un tono de referencia (senoidal, con fade in/out para evitar
/// clicks) como bytes WAV PCM16 mono, listo para reproducirse con
/// cualquier reproductor que acepte audio desde memoria.
class ToneGenerator {
  const ToneGenerator({this.sampleRate = 44100});

  final int sampleRate;

  Uint8List generateWav(double frequencyHz, {Duration duration = const Duration(milliseconds: 1200)}) {
    final sampleCount = (sampleRate * duration.inMilliseconds / 1000).round();
    final samples = Int16List(sampleCount);
    final fadeSamples = (sampleRate * 0.02).round(); // 20ms fade

    for (var i = 0; i < sampleCount; i++) {
      final t = i / sampleRate;
      var amplitude = 0.6;
      if (i < fadeSamples) amplitude *= i / fadeSamples;
      if (i > sampleCount - fadeSamples) {
        amplitude *= (sampleCount - i) / fadeSamples;
      }
      final value = amplitude * math.sin(2 * math.pi * frequencyHz * t);
      samples[i] = (value * 32767).round().clamp(-32768, 32767);
    }

    return _wrapAsWav(samples, sampleRate);
  }

  Uint8List _wrapAsWav(Int16List samples, int sampleRate) {
    final dataLength = samples.lengthInBytes;
    final buffer = ByteData(44 + dataLength);

    void writeString(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        buffer.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    writeString(0, 'RIFF');
    buffer.setUint32(4, 36 + dataLength, Endian.little);
    writeString(8, 'WAVE');
    writeString(12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little); // fmt chunk size
    buffer.setUint16(20, 1, Endian.little); // PCM
    buffer.setUint16(22, 1, Endian.little); // mono
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, sampleRate * 2, Endian.little); // byte rate
    buffer.setUint16(32, 2, Endian.little); // block align
    buffer.setUint16(34, 16, Endian.little); // bits per sample
    writeString(36, 'data');
    buffer.setUint32(40, dataLength, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      buffer.setInt16(44 + i * 2, samples[i], Endian.little);
    }

    return buffer.buffer.asUint8List();
  }
}
