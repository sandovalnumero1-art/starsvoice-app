import 'package:flutter/material.dart';

import '../app_colors.dart';

/// Mini grafico de tendencia con relleno degradado y un punto brillante al
/// final — usado en tarjetas de estadisticas (Home, Progreso).
class MiniSparkline extends StatelessWidget {
  const MiniSparkline({super.key, required this.values, this.width = 140, this.height = 50});

  /// Valores 0..1, al menos 2.
  final List<double> values;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _SparklinePainter(values)),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter(this.values);
  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final dx = size.width / (values.length - 1);
    final points = [
      for (var i = 0; i < values.length; i++)
        Offset(i * dx, size.height - values[i].clamp(0.0, 1.0) * size.height * 0.86 - size.height * 0.05),
    ];
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(
        colors: [AppColors.violet, AppColors.blue, AppColors.aqua],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    final fillPath = Path.from(path)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.blue.withValues(alpha: 0.28), AppColors.aqua.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(path, line);
    final last = points.last;
    canvas.drawCircle(last, 7, Paint()..color = AppColors.aqua.withValues(alpha: 0.25));
    canvas.drawCircle(last, 3.2, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) => oldDelegate.values != values;
}
