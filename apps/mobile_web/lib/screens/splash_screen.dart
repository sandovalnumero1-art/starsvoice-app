import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart' as l10n;

/// Duracion total del splash de StarsVoice.
const splashDuration = Duration(milliseconds: 7800);

/// Splash de StarsVoice (7,8 s): un pentagrama se dibuja, ocho estrellas
/// suben por el como notas, se juntan alrededor de un microfono que se
/// traza solo, y aparece "StarsVoice · Descubre tu voz". Replica el diseño
/// "Splash · 7,8 s" sobre un lienzo de 390 x 844.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: splashDuration)..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _bg,
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: 390,
            height: 844,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value * splashDuration.inMilliseconds / 1000;
                // Salida de la escena (7,3 s a 7,8 s).
                final out = _seg(t, 7.3, 0.5, Curves.easeIn);
                return Stack(
                  children: [
                    Positioned.fill(child: CustomPaint(painter: _BackdropPainter(t))),
                    Positioned.fill(
                      child: Opacity(
                        opacity: 1 - out,
                        child: Transform.scale(
                          scale: 1 + 0.015 * out,
                          child: Stack(
                            children: [
                              Positioned.fill(child: CustomPaint(painter: _ScenePainter(t))),
                              _Title(t),
                              _TitleLine(t),
                              _Tagline(t),
                              _Loader(t),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Positioned.fill(child: IgnorePointer(child: _Vignette())),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

const _bg = Color(0xFF07061A);

/// Avance 0..1 de una animacion que empieza en [start] y dura [length] segundos.
double _seg(double t, double start, double length, [Curve curve = Curves.linear]) =>
    curve.transform(((t - start) / length).clamp(0.0, 1.0));

const _easeInOut = Cubic(0.65, 0, 0.35, 1);
const _easeOutExpo = Cubic(0.16, 1, 0.3, 1);

/// Fondo vivo: tres resplandores que respiran y estrellitas que titilan.
class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.t);
  final double t;

  static const _stars = [
    (38.0, 92.0, -0.5),
    (118.0, 58.0, -2.1),
    (246.0, 120.0, -1.2),
    (330.0, 70.0, -3.3),
    (352.0, 210.0, -0.9),
    (60.0, 238.0, -2.7),
    (22.0, 520.0, -1.6),
    (368.0, 500.0, -3.8),
    (300.0, 650.0, -2.4),
    (70.0, 690.0, -0.3),
    (196.0, 168.0, -4.0),
    (160.0, 640.0, -1.9),
  ];

  void _glow(Canvas canvas, double left, double top, double size, Color color, double alpha, double period) {
    final b = 0.5 - 0.5 * math.cos(2 * math.pi * t / period);
    final scale = 1 + 0.08 * b;
    final opacity = 0.85 + 0.15 * b;
    final center = Offset(left + size / 2, top + size / 2);
    final radius = size / 2 * scale;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          radius,
          [
            color.withValues(alpha: alpha * opacity),
            color.withValues(alpha: alpha * 0.27 * opacity),
            color.withValues(alpha: 0),
          ],
          [0, 0.4, 0.68],
        ),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    _glow(canvas, -65, 110, 520, const Color(0xFF5C40E0), 0.3, 6);
    _glow(canvas, 60, 560, 420, const Color(0xFF2DBEB4), 0.12, 8);
    _glow(canvas, -40, -260, 470, const Color(0xFF8C6EFF), 0.14, 9);
    final paint = Paint()..color = Colors.white;
    for (final (x, y, delay) in _stars) {
      final phase = ((t - delay) / 4.5) % 1;
      final opacity = 0.08 + 0.42 * (0.5 - 0.5 * math.cos(2 * math.pi * phase));
      canvas.drawCircle(Offset(x + 0.5, y + 0.5), 0.6, paint..color = Colors.white.withValues(alpha: opacity));
    }
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter oldDelegate) => oldDelegate.t != t;
}

/// Pentagrama, estrellas-nota, halo y microfono.
class _ScenePainter extends CustomPainter {
  _ScenePainter(this.t);
  final double t;

  static final Path _star = () {
    // Estrella de 4 puntas en una caja de 100 x 100.
    return Path()
      ..moveTo(50, 0)
      ..cubicTo(54, 34, 66, 46, 100, 50)
      ..cubicTo(66, 54, 54, 66, 50, 100)
      ..cubicTo(46, 66, 34, 54, 0, 50)
      ..cubicTo(34, 46, 46, 34, 50, 0)
      ..close();
  }();

  static const _moves = [
    Offset(117, -48),
    Offset(113, -41),
    Offset(55, -56),
    Offset(-21, -103),
    Offset(11, -96),
    Offset(-83, -103),
    Offset(-87, -96),
    Offset(-145, -123),
  ];
  static const _twinkleDelays = [4.4, 4.7, 5.0, 4.55, 4.85, 5.15, 4.6, 4.9];

  void _drawPartial(Canvas canvas, Path path, double progress, Paint paint) {
    if (progress <= 0) return;
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * progress), paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    // --- Pentagrama (se dibuja y se va a los 2,85 s). ---
    final staffAlpha = 1 - _seg(t, 2.85, 0.45, Curves.easeIn);
    if (staffAlpha > 0) {
      final staffShader = ui.Gradient.linear(
        const Offset(20, 0),
        const Offset(370, 0),
        [
          const Color(0x00A78BFA),
          const Color(0xFFA78BFA),
          const Color(0xFF7DC3FA),
          const Color(0xFF6EE7D0),
          const Color(0x006EE7D0),
        ],
        [0, 0.18, 0.6, 0.85, 1],
      );
      final linePaint = Paint()
        ..shader = staffShader
        ..strokeWidth = 0.8
        ..style = PaintingStyle.stroke;
      canvas.saveLayer(Offset.zero & size, Paint()..color = Colors.white.withValues(alpha: 0.5 * staffAlpha));
      for (var i = 0; i < 5; i++) {
        final p = _seg(t, 0.2 + i * 0.08, 1, _easeInOut);
        final y = 384.0 + i * 14;
        if (p > 0) canvas.drawLine(Offset(20, y), Offset(20 + 350 * p, y), linePaint);
      }
      canvas.restore();
      final ledger = _seg(t, 1.05, 0.3, Curves.easeOut);
      if (ledger > 0) {
        canvas.drawLine(
          const Offset(48, 454),
          Offset(48 + 24 * ledger, 454),
          Paint()
            ..color = const Color(0xFFA78BFA).withValues(alpha: 0.6 * staffAlpha)
            ..strokeWidth = 0.8,
        );
      }
      final contour = Path()..moveTo(60, 454);
      for (var k = 1; k < 8; k++) {
        contour.lineTo(60 + 40.0 * k, 454 - 7.0 * k);
      }
      _drawPartial(
        canvas,
        contour,
        _seg(t, 1.2, 1.4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Colors.white.withValues(alpha: 0.3 * staffAlpha),
      );
    }

    // --- Halo detras del microfono. ---
    final halo = _seg(t, 3.6, 1.4, Curves.easeOut);
    if (halo > 0) {
      const center = Offset(195, 344);
      canvas.drawCircle(
        center,
        120,
        Paint()
          ..shader = ui.Gradient.radial(
            center,
            120,
            [
              const Color(0xFF7C5CFF).withValues(alpha: 0.42 * halo),
              const Color(0xFF5AC8E6).withValues(alpha: 0.1 * halo),
              const Color(0x00000000),
            ],
            [0, 0.45, 0.7],
          ),
      );
    }

    // --- Microfono que se traza solo. ---
    final micPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = ui.Gradient.linear(
        const Offset(159, 282),
        const Offset(231, 406),
        [
          const Color(0xFFE4DCFF).withValues(alpha: 0.8),
          const Color(0xFFA9B8FF).withValues(alpha: 0.8),
          const Color(0xFF8FD8F0).withValues(alpha: 0.8),
        ],
        [0, 0.55, 1],
      );
    final capsule = Path()
      ..moveTo(195, 282)
      ..arcToPoint(const Offset(213, 300), radius: const Radius.circular(18))
      ..lineTo(213, 344)
      ..arcToPoint(const Offset(177, 344), radius: const Radius.circular(18))
      ..lineTo(177, 300)
      ..arcToPoint(const Offset(195, 282), radius: const Radius.circular(18))
      ..close();
    final cradle = Path()
      ..moveTo(159, 330)
      ..quadraticBezierTo(159, 384, 195, 384)
      ..quadraticBezierTo(231, 384, 231, 330);
    _drawPartial(canvas, capsule, _seg(t, 3.95, 1.1, _easeInOut), micPaint);
    _drawPartial(canvas, cradle, _seg(t, 4.15, 1.1, _easeInOut), micPaint);
    _drawPartial(
      canvas,
      Path()
        ..moveTo(195, 384)
        ..lineTo(195, 406),
      _seg(t, 4.45, 0.5, _easeInOut),
      micPaint,
    );
    _drawPartial(
      canvas,
      Path()
        ..moveTo(177, 406)
        ..lineTo(213, 406),
      _seg(t, 4.6, 0.6, _easeInOut),
      micPaint,
    );

    // --- Estrellas-nota: aparecen sobre el pentagrama y suben al microfono. ---
    for (var k = 0; k < 8; k++) {
      final appear = 1.2 + 0.2 * k;
      final move = _seg(t, 3 + 0.04 * k, 0.9, _easeInOut);
      final base = Offset(60 + 40.0 * k, 454 - 7.0 * k);
      final at = base + _moves[k] * move;

      final ping = ((t - appear) / 0.9).clamp(0.0, 1.0);
      if (ping > 0 && ping < 1) {
        final opacity = ping < 0.2 ? ping / 0.2 * 0.7 : 0.7 * (1 - (ping - 0.2) / 0.8);
        canvas.drawCircle(
          at,
          15 * (0.3 + 1.7 * Curves.easeOut.transform(ping)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = const Color(0xFFC4B5FD).withValues(alpha: 0.6 * opacity),
        );
      }

      final pop = _seg(t, appear, 0.5, _easeOutExpo);
      if (pop <= 0) continue;
      final twinkle = t < _twinkleDelays[k]
          ? 1.0
          : 1 - 0.55 * (0.5 - 0.5 * math.cos(2 * math.pi * (t - _twinkleDelays[k]) / 2.6));
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate((1 - pop) * -math.pi / 4);
      canvas.scale(pop * 0.18);
      canvas.translate(-50, -50);
      canvas.drawPath(
        _star,
        Paint()
          ..color = const Color(0xFFCEC2FF).withValues(alpha: 0.9 * pop * twinkle)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
      );
      canvas.drawPath(
        _star,
        Paint()..color = (k == 7 ? Colors.white : const Color(0xFFF4F2FF)).withValues(alpha: pop * twinkle),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ScenePainter oldDelegate) => oldDelegate.t != t;
}

/// "Stars" + "Voice" (cursiva lila) que suben desde abajo de su renglon.
class _Title extends StatelessWidget {
  const _Title(this.t);
  final double t;

  Widget _word(String text, double start, {bool italic = false}) {
    final p = _seg(t, start, 1.1, _easeOutExpo);
    return ClipRect(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(3, 2, 3, 6),
        child: FractionalTranslation(
          translation: Offset(0, 1.1 * (1 - p)),
          child: Opacity(
            opacity: p,
            child: Text(
              text,
              style: AppTypography.wordmark.copyWith(
                fontSize: 56,
                decoration: TextDecoration.none,
                height: 1.12,
                letterSpacing: -0.56,
                fontStyle: italic ? FontStyle.italic : FontStyle.normal,
                color: italic ? const Color(0xFFCFC4FF) : const Color(0xFFF5F3FF),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 446,
      left: 0,
      right: 0,
      child: Semantics(
        label: 'StarsVoice',
        // Si la fuente no entra en pantallas angostas, se achica en vez de cortarse.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _word('Stars', 4.6),
              Transform.translate(offset: const Offset(-6, 0), child: _word('Voice', 4.72, italic: true)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Raya bajo el titulo: se abre desde el centro y un degradado de colores
/// (violeta, celeste, rosa, dorado) corre por ella.
class _TitleLine extends StatelessWidget {
  const _TitleLine(this.t);
  final double t;

  @override
  Widget build(BuildContext context) {
    final p = _seg(t, 5.0, 1.2, _easeOutExpo);
    if (p <= 0) return const SizedBox.shrink();
    final shift = (t * 0.45) % 1.0;
    return Positioned(
      top: 510,
      left: 0,
      right: 0,
      child: Center(
        child: Opacity(
          opacity: p,
          child: Container(
            width: 250 * p,
            height: 3,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: LinearGradient(
                colors: const [
                  Color(0xFF8E7BFF),
                  Color(0xFF6FE3FF),
                  Color(0xFFFFFFFF),
                  Color(0xFFFF7EC8),
                  Color(0xFFFFC46B),
                  Color(0xFF8E7BFF),
                ],
                tileMode: TileMode.repeated,
                begin: Alignment(-1 + shift * 2, 0),
                end: Alignment(1 + shift * 2, 0),
              ),
              boxShadow: [BoxShadow(color: const Color(0xFF8E7BFF).withValues(alpha: 0.55), blurRadius: 12)],
            ),
          ),
        ),
      ),
    );
  }
}

/// "DESCUBRE TU VOZ": entra abriendose y enfocandose.
class _Tagline extends StatelessWidget {
  const _Tagline(this.t);
  final double t;

  @override
  Widget build(BuildContext context) {
    final p = _seg(t, 5.3, 1.4, _easeOutExpo);
    if (p <= 0) return const SizedBox.shrink();
    final spacing = 11 * (0.9 - 0.4 * p);
    return Positioned(
      top: 524,
      left: 0,
      right: 0,
      child: Opacity(
        opacity: p,
        child: ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 4 * (1 - p), sigmaY: 4 * (1 - p)),
          child: Padding(
            padding: EdgeInsets.only(left: spacing),
            child: Text(
              l10n.t('DESCUBRE TU VOZ'),
              textAlign: TextAlign.center,
              style: AppTypography.mono(size: 11, color: const Color(0xFFC9CCE6), letterSpacing: spacing).copyWith(decoration: TextDecoration.none),
            ),
          ),
        ),
      ),
    );
  }
}

/// Barrita de carga con un brillo que va y viene.
class _Loader extends StatelessWidget {
  const _Loader(this.t);
  final double t;

  @override
  Widget build(BuildContext context) {
    final p = _seg(t, 5.7, 0.8, Curves.easeOut);
    if (p <= 0) return const SizedBox.shrink();
    final phase = const Cubic(0.45, 0, 0.55, 1).transform(((t - 5.7) / 1.4) % 1);
    return Positioned(
      top: 772,
      left: 175,
      child: Opacity(
        opacity: p,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: Container(
            width: 40,
            height: 2,
            color: Colors.white.withValues(alpha: 0.08),
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  left: -16 + 56 * phase,
                  top: 0,
                  child: Container(
                    width: 16,
                    height: 2,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [Color(0x00C4B5FD), Color(0xFFE4DCFF), Color(0x008FD8F0)]),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Vignette extends StatelessWidget {
  const _Vignette();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        center: Alignment(0, -0.12),
        radius: 0.9,
        colors: [Color(0x00000000), Color(0x00000000), Color(0x99000000)],
        stops: [0, 0.55, 1],
      ),
    ),
  );
}
