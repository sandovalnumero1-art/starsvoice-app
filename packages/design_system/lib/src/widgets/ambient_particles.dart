import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../decor_loop.dart';

class _ParticleSpec {
  _ParticleSpec(this.x, this.startY, this.phase, this.duration, this.sx, this.color, this.size);
  final double x;
  final double startY;
  final double phase;
  final double duration;
  final double sx;
  final Color color;
  final double size;
}

/// Motas, chispas y notas musicales que suben lentamente desapareciendo --
/// el "polvo de estrellas" ambiental del mockup Aurora (`.mote`, `.spark`,
/// `.fnote`).
///
/// Rendimiento: todo se dibuja con UN solo CustomPainter (sin widgets,
/// sin sombras con blur ni capas de opacidad por particula) dentro de un
/// RepaintBoundary, asi animarlo no repinta el resto de la pantalla.
class AmbientParticles extends StatefulWidget {
  const AmbientParticles({super.key, this.count = 9, this.notes = 6});

  final int count;

  /// Notas musicales que suben girando.
  final int notes;

  @override
  State<AmbientParticles> createState() => _AmbientParticlesState();
}

class _AmbientParticlesState extends State<AmbientParticles> with DecorLoopHost {
  // 30 repintados por segundo alcanzan para particulas que suben lento.
  late final _loop = decorLoop(const Duration(seconds: 20), fps: 30);
  late final List<_ParticleSpec> _specs = _generate(widget.count);
  late final List<_ParticleSpec> _noteSpecs = _generateNotes(widget.notes);

  static List<_ParticleSpec> _generate(int count) {
    final rnd = math.Random(7);
    const colors = [AppColors.aqua, AppColors.pink, AppColors.blue, AppColors.violet, AppColors.amber];
    return List.generate(count, (i) {
      return _ParticleSpec(
        rnd.nextDouble(),
        0.55 + rnd.nextDouble() * 0.4,
        rnd.nextDouble(),
        // Divisor exacto del ciclo de 20s: el loop no "salta".
        20 / (2 + rnd.nextInt(2)),
        (rnd.nextDouble() - 0.5) * 46,
        colors[i % colors.length],
        i % 4 == 0 ? 3.0 : 2.0,
      );
    });
  }

  static List<_ParticleSpec> _generateNotes(int count) {
    final rnd = math.Random(21);
    const colors = [AppColors.violet, AppColors.pink, AppColors.aqua, AppColors.amber];
    return List.generate(count, (i) {
      return _ParticleSpec(
        0.06 + rnd.nextDouble() * 0.88,
        0.62 + rnd.nextDouble() * 0.26,
        i / count,
        5,
        (rnd.nextDouble() - 0.5) * 28,
        colors[i % colors.length],
        16 + rnd.nextDouble() * 9,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _ParticlesPainter(animation: _loop, specs: _specs, notes: _noteSpecs),
        ),
      ),
    );
  }
}

class _ParticlesPainter extends CustomPainter {
  _ParticlesPainter({required this.animation, required this.specs, required this.notes}) : super(repaint: animation);

  final DecorLoop animation;
  final Paint _paint = Paint();
  final List<_ParticleSpec> specs;
  final List<_ParticleSpec> notes;

  static final Map<String, TextPainter> _glyphCache = {};

  static TextPainter _glyph(IconData icon, Color color, double size) {
    final key = '${icon.codePoint}-${color.toARGB32()}-${size.round()}';
    return _glyphCache.putIfAbsent(key, () {
      return TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: size.roundToDouble(),
            color: color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final v = animation.value;

    for (final spec in specs) {
      final globalT = (v * 20) / spec.duration + spec.phase;
      final t = globalT - globalT.floorToDouble();
      double opacity;
      if (t < 0.15) {
        opacity = (t / 0.15) * 0.95;
      } else if (t < 0.6) {
        opacity = 0.95;
      } else if (t < 0.8) {
        opacity = 0.95 - ((t - 0.6) / 0.2) * 0.45;
      } else {
        opacity = 0.5 - ((t - 0.8) / 0.2) * 0.5;
      }
      opacity = opacity.clamp(0.0, 1.0);
      if (opacity <= 0.01) continue;
      final riseT = t < 0.6 ? (t / 0.6) : 1.0;
      final tail = t >= 0.6 ? (t - 0.6) / 0.4 : 0.0;
      final dy = -riseT * h * 0.3 - tail * h * 0.14;
      final dx = spec.sx * (t < 0.6 ? t / 0.6 : 1 - tail * 0.5);
      final center = Offset(spec.x * w + dx, spec.startY * h + dy);

      // Halo suave con degradado radial (sin blur) + nucleo.
      canvas.drawCircle(center, spec.size * 3, _paint..color = spec.color.withValues(alpha: 0.10 * opacity));
      canvas.drawCircle(center, spec.size * 1.6, _paint..color = spec.color.withValues(alpha: 0.22 * opacity));
      canvas.drawCircle(center, spec.size / 2, _paint..color = spec.color.withValues(alpha: opacity));
    }

    for (var i = 0; i < notes.length; i++) {
      final spec = notes[i];
      final globalT = (v * 20) / spec.duration + spec.phase;
      final t = globalT - globalT.floorToDouble();
      final opacity =
          (t < 0.12
                  ? t / 0.12 * 0.85
                  : t < 0.85
                  ? 0.85 - (t - 0.12) / 0.73 * 0.45
                  : 0.4 * (1 - (t - 0.85) / 0.15))
              .clamp(0.0, 1.0);
      if (opacity <= 0.01) continue;
      final half = t < 0.5;
      final k = half ? t / 0.5 : (t - 0.5) / 0.5;
      final dx = half ? spec.sx * k : spec.sx * (1 - 1.5 * k);
      final dy = half ? 20 - 80 * k : -60 - 70 * k;
      final rot = (half ? (-8 + 16 * k) : (8 - 14 * k)) * math.pi / 180;
      final scale = half ? 0.7 + 0.3 * k : 1 - 0.2 * k;
      // Opacidad cuantizada en 12 niveles: el glifo se cachea ya transparente,
      // sin capas extra (saveLayer) por nota.
      final alphaLevel = (opacity * 12).round() / 12;
      final glyph = _glyph(
        i.isEven ? Icons.music_note : Icons.audiotrack,
        spec.color.withValues(alpha: alphaLevel),
        spec.size,
      );

      canvas.save();
      canvas.translate(spec.x * w + dx, spec.startY * h + dy);
      canvas.rotate(rot);
      canvas.scale(scale);
      canvas.drawCircle(Offset.zero, spec.size * 1.5, _paint..color = spec.color.withValues(alpha: 0.08 * opacity));
      canvas.drawCircle(Offset.zero, spec.size * 0.9, _paint..color = spec.color.withValues(alpha: 0.16 * opacity));
      glyph.paint(canvas, Offset(-glyph.width / 2, -glyph.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlesPainter oldDelegate) => false;
}
