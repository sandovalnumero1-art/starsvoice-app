import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../decor_loop.dart';

/// "Pentagrama vivo": 5 lineas de pentagrama que se ondulan y respiran
/// como una voz sostenida -- el motivo central del mockup Aurora. Las
/// puntas se desvanecen para que se funda con el fondo. Encima viajan
/// notas de colores montadas en las lineas, como una melodia que pasa.
/// Decorativo.
///
/// Rendimiento: sin capas de opacidad/mascara ni blur por cuadro; la
/// opacidad y el desvanecido de las puntas van dentro del propio trazo, y
/// todo vive en un RepaintBoundary.
class LivingStaff extends StatefulWidget {
  const LivingStaff({super.key, this.height = 96, this.opacity = 0.45, this.amplitude = 1});

  final double height;
  final double opacity;
  final double amplitude;

  @override
  State<LivingStaff> createState() => _LivingStaffState();
}

class _LivingStaffState extends State<LivingStaff> with DecorLoopHost {
  // 4 compases a 96 BPM: las ondas viajan y respiran en un loop musical.
  late final _loop = decorLoop(const Duration(seconds: 10), fps: 30);

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          height: widget.height,
          width: double.infinity,
          child: CustomPaint(
            painter: _StaffPainter(animation: _loop, amplitude: widget.amplitude, opacity: widget.opacity),
          ),
        ),
      ),
    );
  }
}

class _StaffPainter extends CustomPainter {
  _StaffPainter({required this.animation, required this.amplitude, required this.opacity}) : super(repaint: animation);

  final DecorLoop animation;
  final double amplitude;
  final double opacity;

  // Los degradados de borde solo dependen del tamano: se crean una vez.
  Size? _cachedSize;
  final List<Paint> _halo = [];
  final List<Paint> _line = [];
  final Path _path = Path();

  void _buildPaints(Size size) {
    _cachedSize = size;
    _halo.clear();
    _line.clear();
    final rect = Offset.zero & size;
    Shader edgeFade(Color c, double alpha) => LinearGradient(
      colors: [
        c.withValues(alpha: 0),
        c.withValues(alpha: alpha),
        c.withValues(alpha: alpha),
        c.withValues(alpha: 0),
      ],
      stops: const [0, 0.18, 0.82, 1],
    ).createShader(rect);
    for (var i = 0; i < 5; i++) {
      final a = _alphas[i] * opacity;
      // Halo: trazo ancho y tenue (en vez de un blur, que es caro por cuadro).
      _halo.add(
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..shader = edgeFade(_colors[i], a * 0.22),
      );
      _line.add(
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round
          ..shader = edgeFade(_colors[i], a),
      );
    }
  }

  static const _colors = [AppColors.violet, AppColors.pink, AppColors.aqua, AppColors.amber, AppColors.blue];
  static const _alphas = [0.55, 0.7, 0.85, 0.55, 0.7];
  static const _speeds = [2.0, 1.6, 1.4, 1.4, 1.0];

  /// Altura de la linea [i] del pentagrama en [x].
  double _lineY(int i, double x, double t, Size size) {
    final h = size.height;
    final baseY = h * (0.3 + i * 0.1);
    final breath = 0.25 + 0.75 * (0.5 + 0.5 * math.sin(2 * math.pi * (t * 2 + i * 0.12)));
    final phase = 2 * math.pi * t * _speeds[i];
    final amp = h * 0.13 * amplitude * breath;
    final u = x / size.width * 2 * math.pi;
    return baseY + amp * math.sin(u * 1.5 - phase + i * 0.9) + amp * 0.35 * math.sin(u * 3.2 + phase * 1.3 + i * 2.1);
  }

  // La melodia que pasa: linea del pentagrama, desfase y color de cada nota.
  static const _noteLines = [2, 1, 3, 2, 0, 1, 4, 2];
  static const _noteColors = [
    AppColors.pink,
    AppColors.aqua,
    AppColors.amber,
    AppColors.violet,
    AppColors.blue,
    AppColors.pink,
    AppColors.aqua,
    AppColors.amber,
  ];
  final Paint _notePaint = Paint();
  final Paint _stemPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    final w = size.width;
    if (_cachedSize != size) _buildPaints(size);
    for (var i = 0; i < 5; i++) {
      final path = _path..reset();
      for (var x = 0.0; x <= w + 8; x += 8) {
        final y = _lineY(i, x, t, size);
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }

      canvas.drawPath(path, _halo[i]);
      canvas.drawPath(path, _line[i]);
    }

    // Notas que viajan de izquierda a derecha montadas en las lineas.
    final head = (size.height * 0.075).clamp(3.5, 7.0);
    for (var n = 0; n < _noteLines.length; n++) {
      final p = (t + n / _noteLines.length) % 1.0;
      final x = -30 + p * (w + 60);
      final fade = math.sin(math.pi * (x / w).clamp(0.0, 1.0));
      if (fade <= 0.02) continue;
      final y = _lineY(_noteLines[n], x, t, size);
      final color = _noteColors[n];
      final a = (0.95 * fade * (0.55 + 0.45 * opacity / 0.45)).clamp(0.0, 1.0);
      canvas.drawCircle(Offset(x, y), head * 2.6, _notePaint..color = color.withValues(alpha: 0.16 * a));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(-0.38);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: head * 2.3, height: head * 1.6),
        _notePaint..color = color.withValues(alpha: a),
      );
      canvas.restore();
      // Plica hacia arriba (y corchea en las pares).
      final stemX = x + head * 1.05;
      canvas.drawLine(
        Offset(stemX, y - head * 0.2),
        Offset(stemX, y - head * 4.2),
        _stemPaint..color = color.withValues(alpha: a),
      );
      if (n.isEven) {
        canvas.drawLine(
          Offset(stemX, y - head * 4.2),
          Offset(stemX + head * 1.6, y - head * 2.9),
          _stemPaint..color = color.withValues(alpha: a),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _StaffPainter oldDelegate) =>
      oldDelegate.amplitude != amplitude || oldDelegate.opacity != opacity;
}
