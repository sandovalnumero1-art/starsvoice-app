import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_motion.dart';
import '../app_shadows.dart';
import '../app_spacing.dart';
import '../decor_loop.dart';

/// Tarjeta base del sistema de diseno: esquinas redondeadas, espacio
/// interno generoso, sombra muy suave. [elevated] usa el tono de
/// profundidad mas claro para destacar sobre otras tarjetas.
///
/// [sheen] agrega un barrido de luz diagonal periodico (para tarjetas
/// destacadas: resultado del dia, nivel). [halo] agrega un borde en
/// degradado que gira lentamente (para la tarjeta mas importante de la
/// pantalla, maximo una por pantalla). [accent] tine la tarjeta y su borde
/// (cada seccion tiene su color).
class PremiumCard extends StatelessWidget {
  const PremiumCard({
    super.key,
    required this.child,
    this.elevated = false,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.sheen = false,
    this.halo = false,
    this.accent = AppColors.violet,
  });

  final Widget child;
  final bool elevated;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final bool sheen;
  final bool halo;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.lg);
    final base = elevated ? AppColors.cardElevated : AppColors.card;
    Widget card = Container(
      decoration: BoxDecoration(
        // Luz de color desde la esquina: la tarjeta deja de ser gris plano.
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(accent.withValues(alpha: elevated ? 0.42 : 0.32), base),
            base,
            Color.alphaBlend(accent.withValues(alpha: 0.16), base),
          ],
          stops: const [0, 0.55, 1],
        ),
        borderRadius: radius,
        border: Border.all(color: accent.withValues(alpha: elevated ? 0.45 : 0.32)),
        boxShadow: [
          ...(elevated ? AppShadows.cardElevated : AppShadows.card),
          BoxShadow(color: accent.withValues(alpha: elevated ? 0.22 : 0.1), blurRadius: 30, offset: const Offset(0, 10)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          RepaintBoundary(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
            ),
          ),
          // Filo de luz arriba, del color de la seccion.
          Positioned(
            top: 0,
            left: 18,
            right: 18,
            height: 1.6,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [accent.withValues(alpha: 0), accent.withValues(alpha: 0.9), accent.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
          if (sheen)
            const Positioned.fill(
              child: IgnorePointer(child: RepaintBoundary(child: _SheenSweep())),
            ),
        ],
      ),
    );

    if (halo) {
      card = _AnimatedHalo(radius: AppRadius.lg, accent: accent, child: card);
    }

    if (onTap != null) {
      card = _PressSpring(child: card);
    }

    return card;
  }
}

/// Se hunde al tocar y vuelve con resorte al soltar.
class _PressSpring extends StatefulWidget {
  const _PressSpring({required this.child});
  final Widget child;

  @override
  State<_PressSpring> createState() => _PressSpringState();
}

class _PressSpringState extends State<_PressSpring> {
  bool _down = false;

  void _set(bool value) {
    if (_down != value) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? 0.965 : 1,
        duration: Duration(milliseconds: _down ? 120 : 420),
        curve: _down ? Curves.easeOut : AppMotion.spring,
        child: widget.child,
      ),
    );
  }
}

class _AnimatedHalo extends StatefulWidget {
  const _AnimatedHalo({required this.child, required this.radius, required this.accent});
  final Widget child;
  final double radius;
  final Color accent;

  @override
  State<_AnimatedHalo> createState() => _AnimatedHaloState();
}

class _AnimatedHaloState extends State<_AnimatedHalo> with DecorLoopHost {
  late final _loop = decorLoop(const Duration(seconds: 5), fps: 30);

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        RepaintBoundary(child: widget.child),
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _HaloBorderPainter(radius: widget.radius, accent: widget.accent, animation: _loop),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HaloBorderPainter extends CustomPainter {
  _HaloBorderPainter({required this.radius, required this.accent, required this.animation}) : super(repaint: animation);
  final double radius;
  final Color accent;
  final DecorLoop animation;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = SweepGradient(
        colors: [
          Colors.transparent,
          Colors.transparent,
          accent.withValues(alpha: 0.95),
          Color.lerp(accent, Colors.white, 0.45)!.withValues(alpha: 0.95),
          (accent == AppColors.violet ? AppColors.aqua : AppColors.pink).withValues(alpha: 0.95),
          Colors.transparent,
        ],
        stops: const [0, 0.47, 0.67, 0.8, 0.92, 1],
        transform: GradientRotation(animation.value * 2 * math.pi),
      ).createShader(rect);
    canvas.drawRRect(rrect.deflate(0.7), paint);
  }

  @override
  bool shouldRepaint(covariant _HaloBorderPainter oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.accent != accent;
}

class _SheenSweep extends StatefulWidget {
  const _SheenSweep();

  @override
  State<_SheenSweep> createState() => _SheenSweepState();
}

class _SheenSweepState extends State<_SheenSweep> with SingleTickerProviderStateMixin {
  // Barrido de 3.15s y luego 3.85s de reposo SIN pedir cuadros (antes el
  // ticker seguia corriendo a 60 fps aunque no se dibujara nada).
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 3150))
    ..addStatusListener(_onStatus)
    ..forward();
  Timer? _idle;

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _idle = Timer(const Duration(milliseconds: 3850), () {
      if (mounted) _controller.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _idle?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _SheenPainter(_controller));
}

class _SheenPainter extends CustomPainter {
  _SheenPainter(this.animation) : super(repaint: animation);
  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    final v = animation.value;
    if (v <= 0 || v >= 1) return;
    final t = Curves.easeInOut.transform(v);
    final w = size.width;
    final bandW = w * 0.35;
    final dx = -w * 0.6 + t * w * 1.6;
    canvas.save();
    canvas.translate(dx + bandW / 2, size.height / 2);
    canvas.rotate(-0.35);
    final band = Rect.fromCenter(center: Offset.zero, width: bandW, height: size.height * 1.8);
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.transparent, Colors.white.withValues(alpha: 0.06), Colors.transparent],
        ).createShader(band),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SheenPainter oldDelegate) => false;
}
