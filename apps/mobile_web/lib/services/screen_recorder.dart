import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Resultado de intentar arrancar la grabacion.
enum ScreenRecordStart { started, denied, needsUpdate }

/// Graba la pantalla de la performance (camara con filtro + notas) con la
/// voz del usuario y la guarda en la galeria. Implementado en Android
/// nativo (MainActivity/ScreenRecorder.kt); el audio lo manda Dart con los
/// mismos bloques del microfono que usa para la afinacion.
class ScreenRecorder {
  static const _channel = MethodChannel('voicea/screen_recorder');

  static bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool _recording = false;
  bool get isRecording => _recording;

  /// [pianoNotes]: las notas del piano guia, para tenerlas listas en la pista del video.
  /// La pista de un karaoke decodificada (PCM16 estereo intercalado a
  /// [sampleRate]), o null si no se pudo / la version no lo soporta.
  Future<Int16List?> decodeAudio(String path, int sampleRate) async {
    if (!isSupported) return null;
    try {
      final pcm = await _channel.invokeMethod<Uint8List>('decodeAudio', {'path': path, 'sampleRate': sampleRate});
      if (pcm == null || pcm.isEmpty) return null;
      return Int16List.view(Uint8List.fromList(pcm).buffer, 0, pcm.lengthInBytes ~/ 2);
    } catch (_) {
      return null;
    }
  }

  /// Si la version instalada graba el audio en estereo.
  Future<bool> stereoSupported() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('stereoSupported') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<ScreenRecordStart> start({required int sampleRate, List<int> pianoNotes = const [], int channels = 1}) async {
    if (!isSupported) return ScreenRecordStart.needsUpdate;
    try {
      final ok =
          await _channel.invokeMethod<bool>('start', {
            'sampleRate': sampleRate,
            'pianoNotes': pianoNotes,
            'channels': channels,
          }) ??
          false;
      _recording = ok;
      return ok ? ScreenRecordStart.started : ScreenRecordStart.denied;
    } on MissingPluginException {
      // La version instalada es anterior a la grabacion (llego por OTA el
      // Dart pero no el codigo nativo).
      return ScreenRecordStart.needsUpdate;
    } on PlatformException {
      return ScreenRecordStart.denied;
    }
  }

  /// Bloque PCM16 mono tal cual sale del microfono.
  void addAudio(Uint8List pcm16) {
    if (!_recording) return;
    _channel.invokeMethod<void>('audio', pcm16).catchError((_) {});
  }

  /// Las notas del piano ya decodificadas (PCM mono a [sampleRate]) para
  /// mezclar el video en Dart. Vacio si la version instalada no lo tiene.
  Future<Map<int, Float32List>> pianoSamples(List<int> midis, int sampleRate) async {
    if (!isSupported) return {};
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>('pianoPcm', {
        'midis': midis,
        'sampleRate': sampleRate,
      });
      final samples = <int, Float32List>{};
      result?.forEach((midi, pcm) {
        if (midi is! int || pcm is! Uint8List) return;
        final data = ByteData.sublistView(pcm);
        samples[midi] = Float32List.fromList([
          for (var i = 0; i < pcm.lengthInBytes ~/ 2; i++) data.getInt16(i * 2, Endian.little) / 32768,
        ]);
      });
      return samples;
    } catch (_) {
      return {};
    }
  }

  /// Nota del piano guia que acaba de sonar: la mezcla el lado nativo
  /// (solo si no se pudo mezclar en Dart).
  void addPianoNote(int midi, double volume) {
    if (!_recording) return;
    _channel.invokeMethod<void>('note', {'midi': midi, 'volume': volume}).catchError((_) {});
  }

  /// Resolucion y fps reales de la ultima grabacion (medidos en Android).
  String? lastStats;

  /// Cierra el video y lo guarda. Devuelve donde quedo (o null si fallo).
  Future<String?> stop() async {
    if (!_recording) return null;
    _recording = false;
    try {
      final result = await _channel.invokeMethod<Object>('stop');
      if (result is Map) {
        lastStats = result['stats'] as String?;
        return result['path'] as String?;
      }
      return result as String?;
    } catch (_) {
      return null;
    }
  }
}
