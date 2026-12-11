import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

import '../services/microphone_access.dart';
import '../services/record_microphone_manager.dart';

/// Muestra en vivo la nota y los cents de desviacion detectados por el
/// microfono. Base para el afinador (Etapa 9+) y para los ejercicios.
class PitchMonitorScreen extends StatefulWidget {
  const PitchMonitorScreen({super.key});

  @override
  State<PitchMonitorScreen> createState() => _PitchMonitorScreenState();
}

class _PitchMonitorScreenState extends State<PitchMonitorScreen> {
  static const _windowSize = 2048;
  static const _converter = FrequencyToNote();

  late final _manager = RecordMicrophoneManager(sampleRate: 44100);
  late final _detector = PitchDetector();
  StreamSubscription<Float32List>? _subscription;
  final _window = <double>[];
  final _level = ValueNotifier<double>(0);

  NoteMatch? _lastMatch;
  bool _listening = false;
  String? _error;

  @override
  void dispose() {
    _subscription?.cancel();
    _manager.dispose();
    _level.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_listening) {
      await _subscription?.cancel();
      await _manager.stop();
      _level.value = 0;
      setState(() => _listening = false);
      return;
    }
    if (!await ensureMicrophoneAccess(context)) return;
    try {
      await _manager.start();
      _subscription = _manager.audioStream.listen(_onChunk);
      setState(() {
        _listening = true;
        _error = null;
      });
    } catch (error) {
      setState(() => _error = t('No se pudo iniciar el microfono: {e}', {'e': error}));
    }
  }

  void _onChunk(Float32List chunk) {
    _level.value = _rmsLevel(chunk);

    _window.addAll(chunk);
    if (_window.length < _windowSize) return;

    final buffer = Float32List.fromList(_window.sublist(_window.length - _windowSize));
    _window.clear();

    final pitch = _detector.detect(buffer, _manager.sampleRate);
    if (!mounted) return;
    setState(() {
      _lastMatch = pitch == null ? null : _converter.convert(pitch.frequencyHz);
    });
  }

  double _rmsLevel(Float32List chunk) {
    if (chunk.isEmpty) return 0;
    var sumSquares = 0.0;
    for (final sample in chunk) {
      sumSquares += sample * sample;
    }
    final rms = math.sqrt(sumSquares / chunk.length);
    // La voz normal ronda 0.02-0.2 de RMS; escalamos para que se note.
    return (math.sqrt(rms) * 2.6).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final match = _lastMatch;
    return AuroraScaffold(
      title: t('Afinación en vivo'),
      accent: AppColors.aqua,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                match != null ? midiToNoteName(match.midiNote) : '--',
                style: Theme.of(context).textTheme.displayLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                match != null ? '${match.frequencyHz.toStringAsFixed(1)} Hz' : t('Esperando señal...'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.xl),
              VoiceWaveform(level: _level, active: _listening),
              const SizedBox(height: AppSpacing.xl),
              if (match != null) TuningIndicator(centsOff: match.centsOff),
              const SizedBox(height: AppSpacing.xxl),
              if (_error != null) ...[
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              GradientButton(
                label: t(_listening ? 'DETENER' : 'EMPEZAR A ESCUCHAR'),
                icon: _listening ? Icons.stop : Icons.mic,
                onPressed: _toggle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
