import 'dart:async';
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:record/record.dart' as rec;

import '../l10n/l10n.dart';

/// Se lanza cuando el usuario no concedio (o bloqueo) el microfono.
class MicrophonePermissionException implements Exception {
  const MicrophonePermissionException({required this.permanentlyDenied});

  /// true si Android ya no volvera a preguntar: hay que abrir Configuracion.
  final bool permanentlyDenied;

  @override
  String toString() => permanentlyDenied
      ? t('El microfono esta bloqueado. Habilitalo desde Configuracion.')
      : t('Necesitamos permiso para usar el microfono.');
}

/// Implementacion real de MicrophoneManager con el paquete `record`
/// (Android/iOS/Web). Pide PCM16 mono y lo convierte a Float32
/// normalizado a [-1, 1] para que PitchDetector lo consuma.
///
/// `start()` pide el permiso de microfono por su cuenta si hace falta, asi
/// TODAS las pantallas que graban (Cantar, Entrenar, prueba de rango,
/// analisis de voz) funcionan aunque el usuario nunca haya pasado por la
/// pantalla "Microfono".
class RecordMicrophoneManager implements MicrophoneManager {
  RecordMicrophoneManager({this.sampleRate = 44100});

  @override
  final int sampleRate;

  final _recorder = rec.AudioRecorder();
  final _controller = StreamController<Float32List>.broadcast();
  StreamSubscription<Uint8List>? _subscription;

  @override
  Stream<Float32List> get audioStream => _controller.stream;

  final _raw = StreamController<Uint8List>.broadcast();

  /// Los mismos bloques en PCM16 crudo (para grabar el video con la voz).
  Stream<Uint8List> get rawPcmStream => _raw.stream;

  Future<bool> _ensurePermission() async {
    // En web el navegador pregunta al empezar a grabar.
    if (kIsWeb) return _recorder.hasPermission();
    var status = await ph.Permission.microphone.status;
    if (status.isGranted) return true;
    status = await ph.Permission.microphone.request();
    return status.isGranted;
  }

  // Fuentes de audio en orden de preferencia. VOICE_RECOGNITION entrega la
  // voz con poco procesado (ideal para medir tono); si el celular no la
  // soporta o no entrega audio, se prueba el microfono comun.
  static const _sources = [rec.AndroidAudioSource.voiceRecognition, rec.AndroidAudioSource.mic];

  /// Cuantos bloques de audio llegaron desde el ultimo start() (diagnostico).
  int chunksReceived = 0;

  Timer? _watchdog;

  @override
  Future<void> start() async {
    if (!await _ensurePermission()) {
      final permanent = !kIsWeb && await ph.Permission.microphone.isPermanentlyDenied;
      throw MicrophonePermissionException(permanentlyDenied: permanent);
    }
    chunksReceived = 0;
    await _startWithSource(0);
  }

  Future<void> _startWithSource(int index) async {
    // Sin esto, cada nota sumaba un oyente mas al mismo stream.
    _watchdog?.cancel();
    await _subscription?.cancel();
    _subscription = null;
    if (await _recorder.isRecording()) await _recorder.stop();

    final stream = await _recorder.startStream(
      rec.RecordConfig(
        encoder: rec.AudioEncoder.pcm16bits,
        sampleRate: sampleRate,
        numChannels: 1,
        // Muchos celulares entregan la voz muy baja; la ganancia
        // automatica la sube para que el detector la "escuche".
        autoGain: true,
        // CLAVE: por defecto el grabador se PAUSA cuando otro sonido toma el
        // audio del celular (y no se reanuda). Como el piano guia suena
        // mientras cantas, el microfono quedaba en pausa desde la primera
        // nota y "no escuchaba". Con esto el microfono nunca se pausa.
        audioInterruption: rec.AudioInterruptionMode.none,
        androidConfig: rec.AndroidRecordConfig(
          audioSource: _sources[index],
          // Por defecto el plugin intenta grabar desde auriculares/relojes
          // Bluetooth conectados, que suelen entregar silencio: siempre el
          // microfono del celular.
          manageBluetooth: false,
        ),
      ),
    );
    _subscription = stream.listen(
      (chunk) {
        chunksReceived++;
        if (_raw.hasListener) _raw.add(chunk);
        if (!_controller.isClosed) _controller.add(_pcm16ToFloat32(chunk));
      },
      onError: (Object error) {
        if (!_controller.isClosed) _controller.addError(error);
      },
    );

    // Si en 1,5 s no llego ni un bloque, esta fuente no anda en este
    // celular: probar la siguiente.
    if (!kIsWeb && index + 1 < _sources.length) {
      _watchdog = Timer(const Duration(milliseconds: 1500), () {
        if (chunksReceived == 0 && _subscription != null) _startWithSource(index + 1);
      });
    }
  }

  @override
  Future<void> stop() async {
    _watchdog?.cancel();
    await _subscription?.cancel();
    _subscription = null;
    if (await _recorder.isRecording()) await _recorder.stop();
  }

  // Lee de a 2 bytes con ByteData: Int16List.view falla (y se pierde el
  // bloque) si el buffer llega con un offset impar.
  Float32List _pcm16ToFloat32(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    final count = bytes.lengthInBytes ~/ 2;
    final floats = Float32List(count);
    for (var i = 0; i < count; i++) {
      floats[i] = data.getInt16(i * 2, Endian.little) / 32768.0;
    }
    return floats;
  }

  void dispose() {
    _watchdog?.cancel();
    _subscription?.cancel();
    _recorder.dispose();
    _controller.close();
    _raw.close();
  }
}
