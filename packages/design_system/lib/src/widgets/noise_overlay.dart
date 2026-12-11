import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Textura de grano muy sutil sobre fondos oscuros. Rompe el look
/// "degradado plano de plantilla generada" dandole una calidad mas
/// filmica a la pantalla.
///
/// Va dentro de un RepaintBoundary: se pinta UNA vez y queda en cache
/// aunque haya animaciones alrededor (antes se repintaba en cada cuadro
/// de cualquier animacion vecina).
class NoiseOverlay extends StatelessWidget {
  const NoiseOverlay({super.key, this.opacity = 0.035});

  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(size: Size.infinite, painter: _NoisePainter(opacity)),
      ),
    );
  }
}

class _NoisePainter extends CustomPainter {
  _NoisePainter(this.opacity);

  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final random = math.Random(7);
    final paint = Paint()..blendMode = ui.BlendMode.plus;
    const dotCount = 1800;
    final points = <ui.Offset>[];
    final alphas = <double>[];
    for (var i = 0; i < dotCount; i++) {
      points.add(Offset(random.nextDouble() * size.width, random.nextDouble() * size.height));
      alphas.add(random.nextDouble());
    }
    // Tres niveles de brillo en vez de un color por punto: 3 llamadas de
    // dibujo en lugar de 1800.
    for (var level = 0; level < 3; level++) {
      final bucket = [
        for (var i = 0; i < dotCount; i++)
          if ((alphas[i] * 3).floor().clamp(0, 2) == level) points[i],
      ];
      paint
        ..color = Colors.white.withValues(alpha: opacity * (level + 1) / 3 * 0.5)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.square;
      canvas.drawPoints(ui.PointMode.points, bucket, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _NoisePainter oldDelegate) => oldDelegate.opacity != opacity;
}
