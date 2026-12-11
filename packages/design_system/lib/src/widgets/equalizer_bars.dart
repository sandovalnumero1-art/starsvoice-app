import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../decor_loop.dart';

/// Ecualizador que late como una cancion sonando: barras de colores que
/// suben y bajan. Decorativo (encabezados, saludos).
///
/// Rendimiento: un solo CustomPainter a 30 fps dentro de un RepaintBoundary.
class EqualizerBars extends StatefulWidget {
  const EqualizerBars({
    super.key,
    this.bars = 5,
    this.height = 14,
    this.barWidth = 3,
    this.gap = 2,
    this.colors = const [AppColors.violet, AppColors.pink, AppColors.amber, AppColors.aqua, AppColors.blue],
  });

  final int bars;
  final double height;
  final double barWidth;
  final double gap;
  final List<Color> colors;

  @override
  State<EqualizerBars> createState() => _EqualizerBarsState();
}

class _EqualizerBarsState extends State<EqualizerBars> with DecorLoopHost {
  late final _loop = decorLoop(const Duration(seconds: 4), fps: 30);

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          width: widget.bars * widget.barWidth + (widget.bars - 1) * widget.gap,
          height: widget.height,
          child: CustomPaint(
            painter: _EqualizerPainter(
              animation: _loop,
              bars: widget.bars,
              barWidth: widget.barWidth,
              gap: widget.gap,
              colors: widget.colors,
            ),
          ),
        ),
      ),
    );
  }
}

class _EqualizerPainter extends CustomPainter {
  _EqualizerPainter({
    required this.animation,
    required this.bars,
    required this.barWidth,
    required this.gap,
    required this.colors,
  }) : super(repaint: animation);

  final DecorLoop animation;
  final int bars;
  final double barWidth;
  final double gap;
  final List<Color> colors;
  final Paint _paint = Paint();

  // Frecuencias enteras (vueltas por ciclo de 4 s): el loop no salta.
  static const _slow = [3, 4, 5, 4, 3, 5, 4];
  static const _fast = [7, 9, 6, 8, 10, 7, 9];

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value * 2 * math.pi;
    for (var i = 0; i < bars; i++) {
      final a = 0.5 + 0.5 * math.sin(t * _slow[i % _slow.length] + i * 1.7);
      final b = 0.5 + 0.5 * math.sin(t * _fast[i % _fast.length] + i * 0.9);
      final level = 0.18 + 0.82 * (0.65 * a + 0.35 * b);
      final h = size.height * level;
      final x = i * (barWidth + gap);
      final rect = Rect.fromLTWH(x, size.height - h, barWidth, h);
      final color = colors[i % colors.length];
      _paint.shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [color, Color.lerp(color, Colors.white, 0.45)!],
      ).createShader(rect);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(barWidth / 2)), _paint);
    }
  }

  @override
  bool shouldRepaint(covariant _EqualizerPainter oldDelegate) => false;
}
