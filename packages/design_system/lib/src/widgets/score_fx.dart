import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_typography.dart';

/// Calificacion de una nota cantada (karaoke con notas, tipo SingStar).
/// Los textos traducidos los pone la app: aca solo vive el color.
enum NoteGrade {
  perfect,
  great,
  good,
  off,
  miss;

  Color get color => switch (this) {
    NoteGrade.perfect => AppColors.warning,
    NoteGrade.great => AppColors.aqua,
    NoteGrade.good => AppColors.blue,
    NoteGrade.off => AppColors.pink,
    NoteGrade.miss => AppColors.textTertiary,
  };

  /// Perfecto y genial suman a la racha.
  bool get isHit => this == NoteGrade.perfect || this == NoteGrade.great;
}

/// Color de cada rango (S, A, B, C, D).
Color rankColor(String rank) => switch (rank) {
  'S' => AppColors.warning,
  'A' => AppColors.aqua,
  'B' => AppColors.blue,
  'C' => AppColors.violet,
  _ => AppColors.pink,
};

/// Estrella de 5 puntas centrada en [c].
Path starPath(Offset c, double radius, {double inner = 0.45, double rotation = -math.pi / 2}) {
  final path = Path();
  for (var k = 0; k < 10; k++) {
    final r = k.isEven ? radius : radius * inner;
    final a = rotation + k * math.pi / 5;
    final p = c + Offset(math.cos(a) * r, math.sin(a) * r);
    if (k == 0) {
      path.moveTo(p.dx, p.dy);
    } else {
      path.lineTo(p.dx, p.dy);
    }
  }
  return path..close();
}

/// Racha y multiplicador en vivo: "x3" grande con "7 RACHA" abajo. Late
/// cada vez que la racha crece y con mas fuerza cuando sube el
/// multiplicador. Ancho fijo para que no mueva lo que tiene al lado.
class ComboBadge extends StatefulWidget {
  const ComboBadge({super.key, required this.combo, required this.multiplier, required this.label, this.width = 58});

  final int combo;
  final int multiplier;

  /// Texto ya traducido que va despues del numero de racha.
  final String label;
  final double width;

  @override
  State<ComboBadge> createState() => _ComboBadgeState();
}

class _ComboBadgeState extends State<ComboBadge> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 460));
  bool _big = false;

  @override
  void didUpdateWidget(covariant ComboBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.combo > oldWidget.combo) {
      _big = widget.multiplier > oldWidget.multiplier;
      _pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Color get _color => switch (widget.multiplier) {
    >= 4 => AppColors.warning,
    3 => AppColors.pink,
    2 => AppColors.aqua,
    _ => Colors.white,
  };

  @override
  Widget build(BuildContext context) {
    final color = _color;
    return SizedBox(
      width: widget.width,
      height: 34,
      child: AnimatedOpacity(
        opacity: widget.combo >= 2 ? 1 : 0,
        duration: const Duration(milliseconds: 250),
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (context, child) {
              final wave = math.sin(math.pi * _pulse.value);
              return Transform.scale(
                scale: 1 + (_big ? 0.45 : 0.2) * wave,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: _big && wave > 0
                        ? [BoxShadow(color: color.withValues(alpha: 0.55 * wave), blurRadius: 18)]
                        : null,
                  ),
                  child: child,
                ),
              );
            },
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'x${widget.multiplier}',
                    style: AppTypography.statNumber(size: 22, color: Colors.white).copyWith(
                      fontStyle: FontStyle.italic,
                      shadows: [Shadow(color: color, blurRadius: 16)],
                    ),
                  ),
                  Text(
                    '${widget.combo} ${widget.label}',
                    maxLines: 1,
                    style: AppTypography.mono(size: 7.5, color: color, letterSpacing: 1.2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rango final (S, A, B, C, D) en una medalla que entra girando y rebota.
class RankBadge extends StatefulWidget {
  const RankBadge({super.key, required this.rank, this.size = 96, this.delay = Duration.zero});

  final String rank;
  final double size;
  final Duration delay;

  @override
  State<RankBadge> createState() => _RankBadgeState();
}

class _RankBadgeState extends State<RankBadge> with SingleTickerProviderStateMixin {
  static const _anim = Duration(milliseconds: 900);
  late final _controller = AnimationController(vsync: this, duration: widget.delay + _anim)..forward();
  late final _curve = CurvedAnimation(
    parent: _controller,
    curve: Interval(widget.delay.inMilliseconds / (widget.delay + _anim).inMilliseconds, 1, curve: Curves.easeOutBack),
  );

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = rankColor(widget.rank);
    final s = widget.size;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _curve,
        builder: (context, child) {
          final v = _curve.value;
          return Opacity(
            opacity: v.clamp(0.0, 1.0),
            child: Transform.rotate(
              angle: (1 - v) * -0.6,
              child: Transform.scale(scale: 0.3 + 0.7 * v, child: child),
            ),
          );
        },
        child: Container(
          width: s,
          height: s,
          padding: EdgeInsets.all(s * 0.04),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(colors: [color, AppColors.violet, AppColors.blue, color]),
            boxShadow: [BoxShadow(color: color.withValues(alpha: 0.55), blurRadius: s * 0.35)],
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [AppColors.cardElevated, AppColors.bgPrimary]),
            ),
            child: Center(
              child: Text(
                widget.rank,
                style: AppTypography.statNumber(size: s * 0.56, color: Colors.white).copyWith(
                  shadows: [
                    Shadow(color: color, blurRadius: s * 0.22),
                    Shadow(color: color.withValues(alpha: 0.6), blurRadius: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// De 0 a [max] estrellas que aparecen de a una con un rebote.
class StarRating extends StatefulWidget {
  const StarRating({super.key, required this.stars, this.max = 5, this.size = 24, this.delay = Duration.zero});

  final int stars;
  final int max;
  final double size;
  final Duration delay;

  @override
  State<StarRating> createState() => _StarRatingState();
}

class _StarRatingState extends State<StarRating> with SingleTickerProviderStateMixin {
  static const _each = 140;
  late final _anim = Duration(milliseconds: _each * widget.max + 420);
  late final _controller = AnimationController(vsync: this, duration: widget.delay + _anim)..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return RepaintBoundary(
      child: SizedBox(
        width: s * widget.max + s * 0.3 * (widget.max - 1),
        height: s * 1.3,
        child: CustomPaint(
          painter: _StarsPainter(
            _controller,
            stars: widget.stars,
            max: widget.max,
            size: s,
            delayMs: widget.delay.inMilliseconds,
            totalMs: (widget.delay + _anim).inMilliseconds,
          ),
        ),
      ),
    );
  }
}

class _StarsPainter extends CustomPainter {
  _StarsPainter(
    this.anim, {
    required this.stars,
    required this.max,
    required this.size,
    required this.delayMs,
    required this.totalMs,
  }) : super(repaint: anim);

  final Animation<double> anim;
  final int stars;
  final int max;
  final double size;
  final int delayMs;
  final int totalMs;

  @override
  void paint(Canvas canvas, Size canvasSize) {
    final ms = anim.value * totalMs - delayMs;
    final paint = Paint();
    for (var i = 0; i < max; i++) {
      final c = Offset(size / 2 + i * size * 1.3, canvasSize.height / 2);
      final local = ((ms - i * _StarRatingState._each) / 420).clamp(0.0, 1.0);
      final filled = i < stars;
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.22);
      canvas.drawPath(starPath(c, size / 2), paint);
      if (!filled || local <= 0) continue;
      final scale = Curves.easeOutBack.transform(local);
      final r = size / 2 * scale;
      paint
        ..style = PaintingStyle.fill
        ..color = AppColors.warning.withValues(alpha: 0.35 * local)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawCircle(c, r * 0.9, paint);
      paint
        ..maskFilter = null
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF1B8), AppColors.warning, AppColors.amber],
        ).createShader(Rect.fromCircle(center: c, radius: r));
      canvas.drawPath(starPath(c, r), paint);
      paint.shader = null;
    }
  }

  @override
  bool shouldRepaint(covariant _StarsPainter old) => old.stars != stars || old.size != size;
}

/// Explosion de estrellitas (una sola vez) para celebrar un resultado.
/// Va detras del contenido y no recibe toques.
class StarBurst extends StatefulWidget {
  const StarBurst({
    super.key,
    this.color = AppColors.warning,
    this.count = 26,
    this.size = 240,
    this.delay = Duration.zero,
  });

  final Color color;
  final int count;
  final double size;
  final Duration delay;

  @override
  State<StarBurst> createState() => _StarBurstState();
}

class _StarBurstState extends State<StarBurst> with SingleTickerProviderStateMixin {
  static const _anim = Duration(milliseconds: 1500);
  late final _controller = AnimationController(vsync: this, duration: widget.delay + _anim)..forward();
  late final List<(double, double, double, double)> _parts = () {
    final random = math.Random(7);
    return [
      for (var i = 0; i < widget.count; i++)
        (
          random.nextDouble() * 2 * math.pi, // angulo
          0.45 + random.nextDouble() * 0.55, // distancia
          2.5 + random.nextDouble() * 4.5, // tamano
          random.nextDouble() * 2 - 1, // giro
        ),
    ];
  }();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.size,
          child: CustomPaint(
            painter: _BurstPainter(
              _controller,
              _parts,
              widget.color,
              widget.delay.inMilliseconds / (widget.delay + _anim).inMilliseconds,
            ),
          ),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.anim, this.parts, this.color, this.start) : super(repaint: anim);

  final Animation<double> anim;
  final List<(double, double, double, double)> parts;
  final Color color;
  final double start;

  @override
  void paint(Canvas canvas, Size size) {
    final v = ((anim.value - start) / (1 - start)).clamp(0.0, 1.0);
    if (v <= 0 || v >= 1) return;
    final c = size.center(Offset.zero);
    final travel = Curves.easeOutCubic.transform(v);
    final life = 1 - Curves.easeIn.transform(v);
    final paint = Paint();
    for (var i = 0; i < parts.length; i++) {
      final (angle, dist, radius, spin) = parts[i];
      final p = c + Offset(math.cos(angle), math.sin(angle)) * (size.width / 2 * dist * travel) + Offset(0, 30 * v * v);
      final tint = i.isEven ? color : Colors.white;
      paint.color = tint.withValues(alpha: 0.9 * life);
      canvas.drawPath(starPath(p, radius * (0.6 + 0.4 * life), rotation: spin * 4 * v - math.pi / 2), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) => false;
}
