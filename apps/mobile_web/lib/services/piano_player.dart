import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import 'package:audioplayers/audioplayers.dart';

/// Piano de cola real (Salamander Grand Piano, Alexander Holm, CC-BY 3.0)
/// grabado nota por nota de C2 a C6 en assets/piano/[midi].mp3. Fuera de
/// ese rango se toca la misma nota una octava mas arriba/abajo.
///
/// Varias voces para que una nota no corte a la anterior de golpe. Si el
/// archivo no esta (version vieja), cae al tono sintetizado.
class PianoPlayer {
  PianoPlayer({int voices = 3})
    : _players = List.generate(
        voices,
        // El piano suena MEZCLADO, sin quitarle el audio a nadie: si pidiera
        // el foco de audio, Android pausaria el microfono mientras cantas.
        (_) => AudioPlayer()..setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build()),
      );

  static const lowestMidi = 36;
  static const highestMidi = 84;

  final List<AudioPlayer> _players;
  final _fallback = const ToneGenerator();
  int _next = 0;

  static String _asset(int midi) => 'piano/$midi.mp3';

  static int sampleMidi(int midi) {
    var m = midi;
    while (m < lowestMidi) {
      m += 12;
    }
    while (m > highestMidi) {
      m -= 12;
    }
    return m;
  }

  /// Copia a cache las notas que se van a usar para que suenen sin demora.
  static Future<void> preload(Iterable<int> midis) async {
    try {
      await AudioCache.instance.loadAll([for (final m in midis.toSet()) _asset(sampleMidi(m))]);
    } catch (_) {}
  }

  /// [stopAfter]: corta la nota (en karaoke en vivo, para que el piano no
  /// tape la voz que se esta midiendo).
  Future<void> play(int midi, {double volume = 1, Duration? stopAfter}) async {
    final player = _players[_next];
    if (stopAfter != null) {
      Future.delayed(stopAfter, () => player.stop().catchError((_) {}));
    }
    _next = (_next + 1) % _players.length;
    try {
      await player.stop();
      await player.play(AssetSource(_asset(sampleMidi(midi))), volume: volume);
    } catch (_) {
      final hz = 440 * math.pow(2, (midi - 69) / 12).toDouble();
      await player.play(BytesSource(_fallback.generateWav(hz)), volume: volume);
    }
  }

  Future<void> stopAll() async {
    for (final player in _players) {
      await player.stop();
    }
  }

  void dispose() {
    for (final player in _players) {
      player.dispose();
    }
  }
}
