import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/technique_academy.dart';

/// Iconos de la academia dibujados a mano (trazo de neon). No dependen de la
/// fuente de iconos de Material, que por OTA no trae los iconos nuevos.
class TechGlyph extends StatelessWidget {
  const TechGlyph(this.id, {super.key, this.size = 24, this.color = Colors.white});
  final String id;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GlyphPainter(TechniqueAcademy.byId(id)?.glyphId ?? id, color));
}

/// Insignia: circulo con degrade y brillo, con el icono adentro.
class TechBadge extends StatelessWidget {
  const TechBadge(this.id, {super.key, required this.color, this.size = 44, this.glow = true});
  final String id;
  final Color color;
  final double size;
  final bool glow;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        center: const Alignment(-0.35, -0.4),
        colors: [color.withValues(alpha: 0.45), color.withValues(alpha: 0.12)],
      ),
      border: Border.all(color: color.withValues(alpha: 0.6), width: 1.2),
      boxShadow: glow ? [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: size * 0.35)] : null,
    ),
    child: TechGlyph(id, size: size * 0.56, color: Colors.white),
  );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.id, this.color);
  final String id;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    canvas.save();
    canvas.scale(k);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;

    void wave(double y, double amp, double cycles, {double x0 = 2, double x1 = 22}) {
      final path = Path()..moveTo(x0, y);
      for (var x = x0; x <= x1; x += 0.5) {
        path.lineTo(x, y - amp * math.sin((x - x0) / (x1 - x0) * cycles * 2 * math.pi));
      }
      canvas.drawPath(path, p);
    }

    switch (id) {
      case 'calentamiento': // sol
        canvas.drawCircle(const Offset(12, 12), 4.2, p);
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          canvas.drawLine(Offset(12 + 7 * math.cos(a), 12 + 7 * math.sin(a)), Offset(12 + 9.6 * math.cos(a), 12 + 9.6 * math.sin(a)), p);
        }
      case 'respiracion': // viento
        canvas.drawPath(Path()..moveTo(3, 9)..lineTo(15, 9)..arcToPoint(const Offset(15, 4), radius: const Radius.circular(2.5), clockwise: false), p);
        canvas.drawPath(Path()..moveTo(3, 13.5)..lineTo(19, 13.5)..arcToPoint(const Offset(19, 7.8), radius: const Radius.circular(2.9)), p);
        canvas.drawPath(Path()..moveTo(3, 18)..lineTo(13, 18)..arcToPoint(const Offset(13, 22), radius: const Radius.circular(2))..moveTo(3, 18), p);
      case 'afinacion': // diana
        canvas.drawCircle(const Offset(12, 12), 9, p);
        canvas.drawCircle(const Offset(12, 12), 5, p);
        canvas.drawCircle(const Offset(12, 12), 1.8, fill);
      case 'vibrato': // onda regular
        wave(12, 4, 3);
      case 'glissando': // curva que sube con flecha
        canvas.drawPath(Path()..moveTo(3, 19)..cubicTo(10, 19, 12, 6, 20, 5), p);
        canvas.drawPath(Path()..moveTo(15.5, 3.6)..lineTo(20.5, 4.8)..lineTo(18.6, 9.4), p);
      case 'melisma': // rulos
        final path = Path()..moveTo(2, 15);
        for (var i = 0; i < 3; i++) {
          final x = 4.0 + i * 6;
          path.cubicTo(x + 4, 15, x + 5, 7, x + 2.2, 7);
          path.cubicTo(x - 0.5, 7, x + 0.5, 15, x + 6, 15);
        }
        canvas.drawPath(path, p);
      case 'runs': // escalera rapida de notas
        for (var i = 0; i < 4; i++) {
          canvas.drawCircle(Offset(5.0 + i * 4.6, 6.0 + i * 3.6), 2, fill);
        }
        canvas.drawLine(const Offset(3, 21), const Offset(10, 21), p..strokeWidth = 1.6);
        canvas.drawLine(const Offset(13, 21), const Offset(21, 21), p);
        p.strokeWidth = 2;
      case 'agilidad': // zigzag
        canvas.drawPath(Path()..moveTo(2, 16)..lineTo(6, 8)..lineTo(10, 16)..lineTo(14, 8)..lineTo(18, 16)..lineTo(22, 8), p);
      case 'mixta': // dos registros que se unen
        canvas.drawCircle(const Offset(9, 12), 6, p);
        canvas.drawCircle(const Offset(15, 12), 6, p);
        canvas.save();
        canvas.clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(9, 12), radius: 6)));
        canvas.drawCircle(const Offset(15, 12), 6, Paint()..color = color.withValues(alpha: 0.55));
        canvas.restore();
      case 'pecho': // corazon
        canvas.drawPath(
          Path()
            ..moveTo(12, 20)
            ..cubicTo(4, 14.5, 2.5, 10, 5, 7)
            ..cubicTo(7.5, 4.2, 11, 5.5, 12, 8.4)
            ..cubicTo(13, 5.5, 16.5, 4.2, 19, 7)
            ..cubicTo(21.5, 10, 20, 14.5, 12, 20)
            ..close(),
          p,
        );
      case 'cabeza': // arcos de sonido hacia arriba
        canvas.drawCircle(const Offset(12, 19), 2, fill);
        for (final r in [5.5, 9.5]) {
          canvas.drawArc(Rect.fromCircle(center: const Offset(12, 19), radius: r), -math.pi * 0.8, math.pi * 0.6, false, p);
        }
      case 'falsete': // pluma
        canvas.drawPath(Path()..moveTo(5, 20)..cubicTo(7, 12, 12, 5, 20, 3)..cubicTo(19, 11, 13, 16, 7, 17.5), p);
        canvas.drawLine(const Offset(4, 21), const Offset(13, 11), p);
      case 'transiciones': // escalones unidos por una curva
        canvas.drawPath(Path()..moveTo(3, 19)..lineTo(8, 19)..cubicTo(12, 19, 12, 6, 16, 6)..lineTo(21, 6), p);
        canvas.drawCircle(const Offset(3, 19), 1.6, fill);
        canvas.drawCircle(const Offset(21, 6), 1.6, fill);
      case 'belting': // megafono con ondas
        canvas.drawPath(Path()..moveTo(3, 10)..lineTo(7, 10)..lineTo(14, 5)..lineTo(14, 19)..lineTo(7, 14)..lineTo(3, 14)..close(), p);
        canvas.drawArc(Rect.fromCircle(center: const Offset(14, 12), radius: 4.5), -0.9, 1.8, false, p);
        canvas.drawArc(Rect.fromCircle(center: const Offset(14, 12), radius: 8), -0.8, 1.6, false, p);
      case 'raspada': // onda aspera
        canvas.drawPath(
          Path()
            ..moveTo(2, 12)
            ..lineTo(4, 7)
            ..lineTo(5.5, 15)
            ..lineTo(7.5, 5)
            ..lineTo(9.5, 18)
            ..lineTo(11.5, 6)
            ..lineTo(13.5, 16)
            ..lineTo(15.5, 8)
            ..lineTo(17.5, 14)
            ..lineTo(19.5, 10)
            ..lineTo(22, 12),
          p..strokeWidth = 1.7,
        );
      case 'resonancia': // ondas concentricas desde un punto
        canvas.drawCircle(const Offset(6, 12), 2, fill);
        for (final r in [5.0, 9.0, 13.0]) {
          canvas.drawArc(Rect.fromCircle(center: const Offset(6, 12), radius: r), -0.75, 1.5, false, p);
        }
      case 'dinamicas': // regulador de crescendo
        canvas.drawLine(const Offset(3, 12), const Offset(21, 5), p);
        canvas.drawLine(const Offset(3, 12), const Offset(21, 19), p);
      case 'legato': // ligadura sobre dos notas
        canvas.drawArc(const Rect.fromLTWH(4, 4, 16, 12), math.pi * 1.1, math.pi * 0.8, false, p);
        canvas.drawOval(Rect.fromCenter(center: const Offset(6.5, 17), width: 5.5, height: 4.2), fill);
        canvas.drawOval(Rect.fromCenter(center: const Offset(17.5, 17), width: 5.5, height: 4.2), fill);
      case 'fraseo': // globo de dialogo con onda
        canvas.drawPath(
          Path()
            ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(2.5, 4, 19, 13), const Radius.circular(4)))
            ..moveTo(7, 17)
            ..lineTo(6, 21)
            ..lineTo(11, 17),
          p,
        );
        wave(10.5, 2, 1.5, x0: 6, x1: 18);
      case 'ornamentos': // destello
        final s = Path()
          ..moveTo(12, 2)
          ..quadraticBezierTo(13, 11, 22, 12)
          ..quadraticBezierTo(13, 13, 12, 22)
          ..quadraticBezierTo(11, 13, 2, 12)
          ..quadraticBezierTo(11, 11, 12, 2)
          ..close();
        canvas.drawPath(s, p);
        canvas.drawCircle(const Offset(19.5, 4.5), 1.4, fill);
      case 'oido': // oreja
        canvas.drawPath(Path()
          ..moveTo(7, 10)
          ..cubicTo(7, 3.5, 17, 3.5, 17, 10)
          ..cubicTo(17, 14, 13, 14, 13, 18)
          ..cubicTo(13, 21.5, 9, 21.5, 8.5, 19), p);
        canvas.drawPath(Path()
          ..moveTo(10.2, 10.5)
          ..cubicTo(10.2, 7.2, 14, 7.2, 14, 10), p);
      case 'progreso': // barras que suben
        for (final (x, top) in [(5.0, 15.0), (10.0, 11.0), (15.0, 13.0), (20.0, 5.0)]) {
          canvas.drawLine(Offset(x, 20), Offset(x, top), p..strokeWidth = 3);
        }
        p.strokeWidth = 2;
        canvas.drawLine(const Offset(2.5, 22), const Offset(21.5, 22), p);
      case 'rutina': // reloj
        canvas.drawCircle(const Offset(12, 13.5), 8, p);
        canvas.drawLine(const Offset(12, 13.5), const Offset(12, 8.5), p);
        canvas.drawLine(const Offset(12, 13.5), const Offset(15.5, 15.5), p);
        canvas.drawLine(const Offset(10, 3), const Offset(14, 3), p);
      case 'anatomia': // esfera de alambre (laboratorio 3D)
        canvas.drawCircle(const Offset(12, 12), 9, p);
        canvas.drawOval(Rect.fromCenter(center: const Offset(12, 12), width: 18, height: 6.5), p..strokeWidth = 1.4);
        canvas.drawOval(Rect.fromCenter(center: const Offset(12, 12), width: 6.5, height: 18), p);
        p.strokeWidth = 2;
        canvas.drawCircle(const Offset(12, 12), 1.6, fill);
      case 'microfono':
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(9, 2.5, 6, 11), const Radius.circular(3)), p);
        canvas.drawArc(const Rect.fromLTWH(5.5, 5, 13, 12), 0.15, math.pi - 0.3, false, p);
        canvas.drawLine(const Offset(12, 17), const Offset(12, 21), p);
        canvas.drawLine(const Offset(8.5, 21.5), const Offset(15.5, 21.5), p);
      case 'boca': // labios
        canvas.drawPath(Path()
          ..moveTo(2.5, 12)
          ..cubicTo(7, 6.5, 10, 8.5, 12, 9.8)
          ..cubicTo(14, 8.5, 17, 6.5, 21.5, 12)
          ..cubicTo(17, 18, 7, 18, 2.5, 12), p);
        canvas.drawLine(const Offset(4, 12), const Offset(20, 12), p..strokeWidth = 1.4);
        p.strokeWidth = 2;
      case 'armonia': // dos notas que suenan juntas
        canvas.drawOval(Rect.fromCenter(center: const Offset(8, 18), width: 6, height: 4.4), fill);
        canvas.drawOval(Rect.fromCenter(center: const Offset(15, 15), width: 6, height: 4.4), fill);
        canvas.drawLine(const Offset(10.8, 18), const Offset(10.8, 6), p);
        canvas.drawLine(const Offset(17.8, 15), const Offset(17.8, 3.5), p);
        canvas.drawLine(const Offset(10.8, 6), const Offset(17.8, 3.5), p..strokeWidth = 3);
        p.strokeWidth = 2;
      case 'escala': // escalera
        canvas.drawPath(Path()
          ..moveTo(2.5, 20)
          ..lineTo(7, 20)
          ..lineTo(7, 15.5)
          ..lineTo(11.5, 15.5)
          ..lineTo(11.5, 11)
          ..lineTo(16, 11)
          ..lineTo(16, 6.5)
          ..lineTo(20.5, 6.5)
          ..lineTo(20.5, 3), p);
      default: // nota musical
        canvas.drawOval(Rect.fromCenter(center: const Offset(9, 18), width: 7, height: 5), fill);
        canvas.drawPath(Path()..moveTo(12.3, 18)..lineTo(12.3, 4)..lineTo(19, 6.5), p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GlyphPainter o) => o.id != id || o.color != color;
}
