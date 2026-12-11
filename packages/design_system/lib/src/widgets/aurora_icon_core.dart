import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../decor_loop.dart';

/// El "nucleo" circular animado que aparece en Login/Splash/Suscripcion:
/// anillo conico girando + anillo punteado + resplandor difuso detras de
/// un icono central. Mismo lenguaje visual en las tres pantallas segun
/// el mockup "Aurora".
class AuroraIconCore extends StatefulWidget {
  const AuroraIconCore({super.key, required this.child, this.size = 104, this.outerSize = 220});

  final Widget child;
  final double size;
  final double outerSize;

  @override
  State<AuroraIconCore> createState() => _AuroraIconCoreState();
}

class _AuroraIconCoreState extends State<AuroraIconCore> with DecorLoopHost {
  // Un solo reloj de 90s (multiplo de 18, 30, 6 y 3s) a 30 fps mueve todas
  // las capas: un unico repintado por tick en vez de 4 tickers a 60 fps.
  late final _loop = decorLoop(const Duration(seconds: 90), fps: 30);

  double get _seconds => _loop.value * 90;
  double _turns(double period) => (_seconds / period) % 1.0;

  @override
  Widget build(BuildContext context) {
    // Rendimiento: cada capa decorativa se pinta UNA vez dentro de un
    // RepaintBoundary y la animacion solo la rota (transformacion barata),
    // en vez de recalcular sombras/blur en cada cuadro.
    return RepaintBoundary(
      child: SizedBox(
        width: widget.outerSize,
        height: widget.outerSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Anillo espectral: barras tipo ecualizador que laten alrededor del nucleo.
            RepaintBoundary(
              child: CustomPaint(
                size: Size(widget.outerSize, widget.outerSize),
                painter: _SpectralRingPainter(animation: _loop, radius: widget.size * 0.62),
              ),
            ),
            // Anillo fino exterior con un punto de luz orbitando.
            AnimatedBuilder(
              animation: _loop,
              builder: (context, child) => Transform.rotate(angle: _turns(18) * 2 * math.pi, child: child),
              child: RepaintBoundary(
                child: Container(
                  width: widget.outerSize * 0.78,
                  height: widget.outerSize * 0.78,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.aqua.withValues(alpha: 0.14)),
                  ),
                  child: Align(
                    alignment: Alignment.topCenter,
                    // Punto de luz: halo con degradado (sin sombra desenfocada).
                    child: Transform.translate(
                      offset: const Offset(0, -12),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              const Color(0xFFAEF5E9),
                              const Color(0xFFAEF5E9),
                              AppColors.blue.withValues(alpha: 0.6),
                              AppColors.blue.withValues(alpha: 0),
                            ],
                            stops: const [0, 0.3, 0.42, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // Anillo interior girando al reves.
            AnimatedBuilder(
              animation: _loop,
              builder: (context, child) => Transform.rotate(angle: -_turns(30) * 2 * math.pi, child: child),
              child: RepaintBoundary(
                child: Container(
                  width: widget.outerSize * 0.56,
                  height: widget.outerSize * 0.56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.aqua.withValues(alpha: 0.16)),
                  ),
                ),
              ),
            ),
            // Resplandor difuso detras del nucleo: manchas de color con degradado
            // radial que giran (se ve como el blur del mockup, sin el costo de
            // desenfocar la capa en cada cuadro).
            RepaintBoundary(
              child: CustomPaint(
                size: Size.square(widget.size * 1.9),
                painter: _GlowPainter(animation: _loop, radius: widget.size * 0.68),
              ),
            ),
            // Nucleo solido con el icono.
            RepaintBoundary(
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.4, -0.6),
                    colors: [AppColors.cardElevated, AppColors.bgPrimary],
                  ),
                  boxShadow: [
                    BoxShadow(color: AppColors.aqua.withValues(alpha: 0.18), spreadRadius: 1),
                    BoxShadow(
                      color: AppColors.violet.withValues(alpha: 0.55),
                      blurRadius: 60,
                      offset: const Offset(0, 20),
                    ),
                  ],
                ),
                child: widget.child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Barras de un ecualizador circular alrededor del nucleo, cada una con su
/// propia fase — imita el `.spec`/`.rb` del mockup Aurora.
class _SpectralRingPainter extends CustomPainter {
  _SpectralRingPainter({required this.animation, required this.radius}) : super(repaint: animation);

  final DecorLoop animation;
  final double radius;
  final Paint _paint = Paint()
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round;

  static const _barCount = 36;
  static const _colors = [AppColors.aqua, AppColors.blue, AppColors.violet];

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    for (var i = 0; i < _barCount; i++) {
      final angle = (i / _barCount) * 2 * math.pi;
      final phase = (i * 0.17) % 1.0;
      final t = (animation.value * 30 + phase) % 1.0;
      final h = 4 + 9 * (0.5 + 0.5 * math.sin(t * 2 * math.pi));
      final color = _colors[i % _colors.length];
      final dir = Offset(math.cos(angle), math.sin(angle));
      final inner = center + dir * radius;
      final outer = center + dir * (radius + h);
      canvas.drawLine(inner, outer, _paint..color = color.withValues(alpha: 0.55));
    }
  }

  @override
  bool shouldRepaint(covariant _SpectralRingPainter oldDelegate) => oldDelegate.radius != radius;
}

/// Cuatro manchas de color (violeta, aqua, violeta profundo, azul) que
/// orbitan despacio y se funden entre si: el halo conico del nucleo.
class _GlowPainter extends CustomPainter {
  _GlowPainter({required this.animation, required this.radius}) : super(repaint: animation);

  final DecorLoop animation;
  final double radius;

  static const _colors = [AppColors.violet, AppColors.aqua, AppColors.violetDeep, AppColors.blue];

  Size? _cachedSize;
  final List<Paint> _paints = [];

  @override
  void paint(Canvas canvas, Size size) {
    if (_cachedSize != size) {
      _cachedSize = size;
      _paints
        ..clear()
        ..addAll([
          for (final c in _colors)
            Paint()
              ..shader = RadialGradient(
                colors: [c.withValues(alpha: 0.55), c.withValues(alpha: 0.22), c.withValues(alpha: 0)],
                stops: const [0, 0.45, 1],
              ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
        ]);
    }
    // Vaiven de 6s (0.3 de vuelta ida y vuelta), como el original.
    final t = (animation.value * 15) % 1.0;
    final swing = (t < 0.5 ? t * 2 : 2 - t * 2) * 2 * math.pi * 0.3;
    final center = size.center(Offset.zero);
    for (var i = 0; i < _colors.length; i++) {
      final angle = swing + i * math.pi / 2;
      final c = center + Offset(math.cos(angle), math.sin(angle)) * radius * 0.28;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.drawCircle(Offset.zero, radius, _paints[i]);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _GlowPainter oldDelegate) => oldDelegate.radius != radius;
}
