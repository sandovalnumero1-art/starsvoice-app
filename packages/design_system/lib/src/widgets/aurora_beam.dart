import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../decor_loop.dart';

/// Haz de luz conico que gira lentamente desde arriba (el `.beam` del
/// mockup Aurora): rayos tenues violeta, celeste y verde agua. Va como
/// hijo directo de un Stack de fondo.
class AuroraBeam extends StatefulWidget {
  const AuroraBeam({super.key, this.top = -310, this.size = 620, this.period = const Duration(seconds: 40)});

  final double top;
  final double size;
  final Duration period;

  @override
  State<AuroraBeam> createState() => _AuroraBeamState();
}

class _AuroraBeamState extends State<AuroraBeam> with DecorLoopHost {
  // Una vuelta cada 40s: 15 repintados por segundo son imperceptibles.
  late final _loop = decorLoop(widget.period, fps: 15);

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: widget.top,
      left: -1000,
      right: -1000,
      height: widget.size,
      child: IgnorePointer(
        child: Center(
          // Sin blur: los rayos ya son degradados suaves. La capa se pinta una
          // vez (RepaintBoundary) y la animacion solo la rota.
          child: AnimatedBuilder(
            animation: _loop,
            builder: (context, child) => Transform.rotate(angle: _loop.value * 2 * math.pi, child: child),
            child: RepaintBoundary(
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => const RadialGradient(
                  colors: [Colors.black, Colors.black, Colors.transparent],
                  stops: [0, 0.55, 1],
                ).createShader(bounds),
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(
                      transform: const GradientRotation(math.pi),
                      colors: [
                        Colors.transparent,
                        AppColors.blue.withValues(alpha: 0.16),
                        Colors.transparent,
                        Colors.transparent,
                        AppColors.aqua.withValues(alpha: 0.12),
                        Colors.transparent,
                        Colors.transparent,
                        AppColors.violet.withValues(alpha: 0.22),
                        Colors.transparent,
                      ],
                      stops: const [0, 0.05, 0.11, 0.42, 0.47, 0.53, 0.83, 0.89, 0.96],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
