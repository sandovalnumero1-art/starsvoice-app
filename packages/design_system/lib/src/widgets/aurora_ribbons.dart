import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../decor_loop.dart';

/// Cintas de aurora boreal que ondulan arriba de cada pantalla: tres
/// bandas de color (el de la seccion, rosa y verde agua) que se mueven a
/// distinto ritmo. Va como hijo de un Stack de fondo. Se anima a 24 fps
/// con [DecorLoop] (no pide cuadros a 60 fps) y se pausa si la pantalla no
/// se ve.
class AuroraRibbons extends StatefulWidget {
  const AuroraRibbons({super.key, this.accent = AppColors.violet, this.height = 260});

  final Color accent;
  final double height;

  @override
  State<AuroraRibbons> createState() => _AuroraRibbonsState();
}

class _AuroraRibbonsState extends State<AuroraRibbons> with DecorLoopHost {
  late final _loop = decorLoop(const Duration(seconds: 14), fps: 24);

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          height: widget.height,
          width: double.infinity,
          child: CustomPaint(painter: _RibbonsPainter(_loop, widget.accent)),
        ),
      ),
    );
  }
}

class _RibbonsPainter extends CustomPainter {
  _RibbonsPainter(this.loop, this.accent) : super(repaint: loop);
  final DecorLoop loop;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value * 2 * math.pi;
    final bands = [
      (accent, 0.30, 26.0, 1.0, 0.0, 0.55),
      (AppColors.pink, 0.44, 20.0, 1.6, 1.7, 0.38),
      (AppColors.aqua, 0.56, 16.0, 0.8, 3.1, 0.32),
      (AppColors.amber, 0.66, 12.0, 2.1, 4.4, 0.18),
    ];
    for (final (color, yFrac, amp, speed, phase, alpha) in bands) {
      final baseY = size.height * yFrac;
      final path = Path()..moveTo(0, 0);
      const steps = 28;
      for (var i = 0; i <= steps; i++) {
        final x = size.width * i / steps;
        final u = i / steps * 2 * math.pi;
        final y = baseY +
            amp * math.sin(u * 1.2 + t * speed + phase) +
            amp * 0.5 * math.sin(u * 2.7 - t * speed * 0.7 + phase * 1.3);
        path.lineTo(x, y);
      }
      path
        ..lineTo(size.width, 0)
        ..close();
      // La cinta brilla en su borde inferior y se desvanece hacia arriba.
      final rect = Rect.fromLTWH(0, 0, size.width, baseY + amp * 1.5);
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0), color.withValues(alpha: alpha * 0.35), color.withValues(alpha: alpha)],
            stops: const [0, 0.7, 1],
          ).createShader(rect),
      );
    }
    // Fundido final hacia el fondo para que no quede un corte.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.bgPrimary.withValues(alpha: 0), AppColors.bgPrimary.withValues(alpha: 0.0), AppColors.bgPrimary],
          stops: const [0, 0.78, 1],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_RibbonsPainter old) => old.accent != accent || old.loop != loop;
}
