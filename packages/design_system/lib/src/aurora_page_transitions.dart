import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_motion.dart';

/// Transicion entre pantallas del mockup Aurora ("barrido de pentagrama"):
/// 5 franjas oscuras -- las 5 lineas del pentagrama, cada una con una
/// linea de luz Aurora en el medio -- se retiran hacia la derecha en
/// cascada mientras la pantalla nueva entra con escala. Registrada en
/// [AppTheme] para que aplique a toda `MaterialPageRoute` sin tocar
/// ninguna pantalla.
class AuroraPageTransitionsBuilder extends PageTransitionsBuilder {
  const AuroraPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 460);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 280);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return _AuroraTransition(animation: animation, secondaryAnimation: secondaryAnimation, child: child);
  }
}

class _AuroraTransition extends StatelessWidget {
  const _AuroraTransition({required this.animation, required this.secondaryAnimation, required this.child});

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([animation, secondaryAnimation]),
      builder: (context, child) {
        final t = AppMotion.expoOut.transform(animation.value);
        final covered = Curves.easeOut.transform(secondaryAnimation.value);
        final entering = animation.status == AnimationStatus.forward;
        return Stack(
          fit: StackFit.expand,
          children: [
            // Al entrar las franjas ya tapan la pagina: sin fundido (una capa
            // extra de pantalla completa por cuadro). Al volver si se funde.
            Opacity(
              opacity: entering ? 1.0 : t.clamp(0.0, 1.0),
              child: Transform.scale(scale: (0.94 + 0.06 * t) * (1 - 0.05 * covered), child: child),
            ),
            if (entering)
              IgnorePointer(
                child: CustomPaint(painter: _StaffWipePainter(progress: animation.value)),
              ),
          ],
        );
      },
      child: child,
    );
  }
}

class _StaffWipePainter extends CustomPainter {
  _StaffWipePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const stripes = 5;
    final h = size.height / stripes;
    for (var k = 0; k < stripes; k++) {
      final local = ((progress - k * 0.07) / 0.62).clamp(0.0, 1.0);
      final remaining = 1 - AppMotion.glide.transform(local);
      if (remaining <= 0) continue;
      final w = size.width * remaining;
      final rect = Rect.fromLTWH(size.width - w, k * h, w, h + 0.5);
      canvas.drawRect(rect, Paint()..color = AppColors.bgPrimary);

      final lineRect = Rect.fromLTWH(rect.left, rect.center.dy - 1, rect.width, 2);
      final shader = const LinearGradient(
        colors: [AppColors.violet, Color(0xFF7AB3FF), AppColors.blue, AppColors.aqua],
        stops: [0, 0.38, 0.55, 1],
      ).createShader(Rect.fromLTWH(0, lineRect.top, size.width, 2));
      // Resplandor: franja ancha y tenue en vez de un blur por cuadro.
      canvas.drawRect(
        lineRect.inflate(4),
        Paint()
          ..shader = shader
          ..color = const Color(0x40FFFFFF),
      );
      canvas.drawRect(lineRect, Paint()..shader = shader);
    }
  }

  @override
  bool shouldRepaint(covariant _StaffWipePainter oldDelegate) => oldDelegate.progress != progress;
}
