import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_motion.dart';

/// Anillo de progreso circular con relleno animado (degradado violeta ->
/// azul) y un glow suave siguiendo el trazo. Para porcentajes destacados
/// (afinacion, estabilidad, nivel).
class RingProgress extends StatefulWidget {
  const RingProgress({
    super.key,
    required this.value,
    this.size = 64,
    this.strokeWidth = 6,
    this.child,
    this.delay = Duration.zero,
  });

  /// 0.0 - 1.0
  final double value;
  final double size;
  final double strokeWidth;
  final Widget? child;
  final Duration delay;

  @override
  State<RingProgress> createState() => _RingProgressState();
}

class _RingProgressState extends State<RingProgress> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  late final _animation = CurvedAnimation(parent: _controller, curve: AppMotion.curve);

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _animation,
            builder: (context, _) {
              return CustomPaint(
                size: Size.square(widget.size),
                painter: _RingPainter(progress: widget.value * _animation.value, strokeWidth: widget.strokeWidth),
              );
            },
          ),
          if (widget.child != null) widget.child!,
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.strokeWidth});

  final double progress;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final track = Paint()
      ..color = AppColors.outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, track);

    if (progress <= 0) return;

    final sweep = 2 * math.pi * progress;
    final shader = const SweepGradient(
      colors: [AppColors.violet, AppColors.blue, AppColors.aqua],
      stops: [0, 0.5, 1],
      transform: GradientRotation(-math.pi / 2),
    ).createShader(rect);

    // Resplandor difuso debajo del trazo.
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 1.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.5)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, strokeWidth * 0.9),
    );

    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );

    // Punto de luz en la punta del arco.
    if (progress > 0.02) {
      final angle = -math.pi / 2 + sweep;
      final head = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      canvas.drawCircle(
        head,
        strokeWidth * 0.9,
        Paint()
          ..color = AppColors.aqua.withValues(alpha: 0.55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, strokeWidth * 0.8),
      );
      canvas.drawCircle(head, strokeWidth * 0.36, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.strokeWidth != strokeWidth;
}
