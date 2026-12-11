import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../decor_loop.dart';

/// Resplandor de fondo que respira y deriva lentamente (loop de ~16-24s),
/// como la luz ambiente de un instrumento encendido.
///
/// Rendimiento: el "desenfoque" es un degradado radial (no un blur real,
/// que costaba recalcularse en cada cuadro) y el circulo se rasteriza una
/// sola vez dentro de un RepaintBoundary; la animacion solo mueve/escala
/// esa capa ya pintada.
class AmbientOrb extends StatefulWidget {
  const AmbientOrb({
    super.key,
    required this.color,
    this.size = 380,
    this.opacity = 0.3,
    this.top,
    this.left,
    this.right,
    this.bottom,
    this.period = const Duration(seconds: 18),
    this.delay = Duration.zero,
  });

  final Color color;
  final double size;
  final double opacity;
  final double? top;
  final double? left;
  final double? right;
  final double? bottom;
  final Duration period;
  final Duration delay;

  @override
  State<AmbientOrb> createState() => _AmbientOrbState();
}

class _AmbientOrbState extends State<AmbientOrb> with DecorLoopHost {
  // Deriva lenta: 20 repintados por segundo se ven igual que 60. El
  // "delay" original ahora es un desfase de fase (no hace falta esperar).
  late final _loop = decorLoop(
    widget.period,
    fps: 20,
    phase: widget.delay.inMilliseconds / widget.period.inMilliseconds,
  );

  @override
  Widget build(BuildContext context) {
    // El blur de radio 70 que tenia antes ensanchaba el circulo: se
    // compensa pintando el degradado un poco mas grande.
    final paintSize = widget.size * 1.35;
    final inset = (paintSize - widget.size) / 2;
    return Positioned(
      top: widget.top == null ? null : widget.top! - inset,
      left: widget.left == null ? null : widget.left! - inset,
      right: widget.right == null ? null : widget.right! - inset,
      bottom: widget.bottom == null ? null : widget.bottom! - inset,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _loop,
          builder: (context, child) {
            final t = _loop.value * 2 * math.pi;
            final dx = 34 * math.cos(t) - 6 * math.cos(t * 2);
            final dy = -26 * math.sin(t) + 10 * math.sin(t * 1.7);
            // Solo traslacion (sin escala): asi la capa ya pintada se
            // reutiliza tal cual en vez de re-rasterizarse cada cuadro.
            return Transform.translate(offset: Offset(dx.roundToDouble(), dy.roundToDouble()), child: child);
          },
          child: RepaintBoundary(
            child: SizedBox(
              width: paintSize,
              height: paintSize,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      widget.color.withValues(alpha: widget.opacity),
                      widget.color.withValues(alpha: widget.opacity * 0.55),
                      widget.color.withValues(alpha: widget.opacity * 0.18),
                      widget.color.withValues(alpha: 0),
                    ],
                    stops: const [0, 0.35, 0.62, 1],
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
