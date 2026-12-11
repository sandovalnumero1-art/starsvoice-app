import 'dart:typed_data';

/// Abstraccion de la captura de microfono en tiempo real. La
/// implementacion real (plugin con platform channels) vive en la app;
/// este paquete solo define el contrato para que PitchDetector y el resto
/// del motor de audio no dependan de un plugin concreto.
abstract class MicrophoneManager {
  /// Tasa de muestreo con la que se entregan los buffers, en Hz.
  int get sampleRate;

  /// Emite buffers de audio mono normalizados a [-1, 1] mientras la
  /// captura esta activa.
  Stream<Float32List> get audioStream;

  Future<void> start();
  Future<void> stop();
}
