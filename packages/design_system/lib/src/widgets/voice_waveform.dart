import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app_colors.dart';

/// Onda de voz: barras que reaccionan al volumen de entrada, con una
/// leve vida ambiente propia (no quedan muertas en silencio). Parte de
/// la identidad visual (degradado violeta->azul), no una onda generica.
/// [level] es la amplitud actual normalizada (0..1); alimentala desde
/// el RMS del buffer de audio en vivo.
class VoiceWaveform extends StatefulWidget {
  const VoiceWaveform({super.key, required this.level, this.barCount = 28, this.height = 64, this.active = true});

  final ValueListenable<double> level;
  final int barCount;
  final double height;
  final bool active;

  @override
  State<VoiceWaveform> createState() => _VoiceWaveformState();
}

class _VoiceWaveformState extends State<VoiceWaveform> with SingleTickerProviderStateMixin {
  late final _idleController = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  // Fase y velocidad fijas por barra: cada una "respira" distinto, se ve
  // organico en vez de un unisono robotico.
  static final List<double> _phase = List.generate(64, (i) => (i * 0.61) % (2 * math.pi));
  static final List<double> _speed = List.generate(64, (i) => 0.7 + (i % 5) * 0.12);

  @override
  void dispose() {
    _idleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: widget.height,
        child: AnimatedBuilder(
          animation: _idleController,
          builder: (context, _) {
            return ValueListenableBuilder<double>(
              valueListenable: widget.level,
              builder: (context, currentLevel, _) {
                final clamped = currentLevel.clamp(0.0, 1.0);
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    for (var i = 0; i < widget.barCount; i++) ...[
                      _Bar(
                        heightFactor: _heightFactorFor(i, clamped),
                        color: Color.lerp(AppColors.violet, AppColors.blue, i / widget.barCount)!,
                        maxHeight: widget.height,
                      ),
                      if (i != widget.barCount - 1) const SizedBox(width: 3),
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  double _heightFactorFor(int i, double clamped) {
    if (!widget.active) return 0.08;
    final t = _idleController.value * 2 * math.pi * _speed[i % _speed.length] + _phase[i % _phase.length];
    final idle = 0.16 + 0.06 * (math.sin(t) * 0.5 + 0.5);
    if (clamped <= 0.02) return idle;
    final reactive = 0.14 + clamped * (0.35 + 0.65 * (math.sin(t * 1.3) * 0.5 + 0.5));
    return math.max(idle, reactive);
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.heightFactor, required this.color, required this.maxHeight});

  final double heightFactor;
  final Color color;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      width: 4,
      height: (heightFactor.clamp(0.06, 1.0)) * maxHeight,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
    );
  }
}
