import 'dart:math' as math;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app_colors.dart';
import '../app_motion.dart';

const _blackPitchClasses = {1, 3, 6, 8, 10};
const _markerAreaHeight = 26.0;
const _zoneAreaHeight = 24.0;

/// Franja de color bajo las teclas (p.ej. registro de pecho, mixta, cabeza).
class PianoZone {
  const PianoZone(this.low, this.high, this.color, this.label);
  final int low;
  final int high;
  final Color color;
  final String label;
}

/// Piano con teclas blancas y negras. Puede mostrar un rango de notas
/// (las teclas se encienden en cascada, con degradado grave -> agudo) y
/// una nota "en vivo" ([activeMidi]): cada vez que se actualiza, esa tecla
/// se enciende con brillo y se desvanece sola, dejando una estela de las
/// notas recientes -- pensado para ver en tiempo real que notas hace una
/// voz.
class PianoKeyboard extends StatefulWidget {
  const PianoKeyboard({
    super.key,
    this.lowestMidi,
    this.highestMidi,
    this.activeMidi,
    this.targetMidi,
    this.zones = const [],
    this.startMidi = 36,
    this.endMidi = 84,
    this.height = 110,
    this.showRangeMarkers = true,
    this.autoplay = false,
  });

  final int? lowestMidi;
  final int? highestMidi;

  /// Nota en vivo. Volver a pasar la misma nota refresca su brillo.
  final int? activeMidi;

  /// Nota objetivo (la que hay que cantar): late con un contorno violeta.
  final int? targetMidi;

  /// Franjas de color bajo las teclas.
  final List<PianoZone> zones;

  /// Primera y ultima nota del teclado (idealmente Do a Do).
  final int startMidi;
  final int endMidi;

  /// Alto total; si hay rango y [showRangeMarkers], incluye el espacio de
  /// los marcadores de abajo.
  final double height;
  final bool showRangeMarkers;

  /// Toca solo (decorativo): arpegios I-IV-V-I que se iluminan dentro del
  /// rango, como si alguien estuviera tocando.
  final bool autoplay;

  @override
  State<PianoKeyboard> createState() => _PianoKeyboardState();
}

class _PianoKeyboardState extends State<PianoKeyboard> with TickerProviderStateMixin {
  static const _glowLife = 0.9; // segundos hasta apagarse

  final Map<int, double> _glow = {};
  Ticker? _ticker;
  Duration _last = Duration.zero;
  int _version = 0;
  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late final _pulse = AnimationController(vsync: this, duration: AppMotion.beat * 2);

  void _syncPulse() {
    if (widget.targetMidi != null && !_pulse.isAnimating) {
      _pulse.repeat();
    } else if (widget.targetMidi == null && _pulse.isAnimating) {
      _pulse.stop();
    }
  }

  bool get _hasRange => widget.lowestMidi != null && widget.highestMidi != null;

  @override
  void initState() {
    super.initState();
    if (_hasRange) {
      _intro.forward();
    } else {
      _intro.value = 1;
    }
    final active = widget.activeMidi;
    if (active != null) _touch(active);
    _syncPulse();
    if (widget.autoplay) _autoplay = Timer.periodic(const Duration(milliseconds: 210), (_) => _playStep());
  }

  Timer? _autoplay;
  int _step = 0;

  // Arpegio de acorde mayor subiendo y bajando, y un silencio al final.
  static const _arpeggio = [0, 4, 7, 12, 16, 12, 7, 4];
  static const _roots = [0, 5, 7, 0];

  void _playStep() {
    if (!mounted || !TickerMode.of(context)) return;
    final phrase = _arpeggio.length + 4;
    final index = _step % phrase;
    final chord = _roots[(_step ~/ phrase) % _roots.length];
    _step++;
    if (index >= _arpeggio.length) return;
    final low = widget.lowestMidi ?? widget.startMidi;
    final high = widget.highestMidi ?? widget.endMidi;
    // Do (o el acorde) mas grave que entre en el rango.
    var base = low + ((chord - low) % 12 + 12) % 12;
    if (base + 16 > high && base - 12 >= widget.startMidi) base -= 12;
    final midi = base + _arpeggio[index];
    if (midi >= widget.startMidi && midi <= widget.endMidi) _touch(midi);
  }

  @override
  void didUpdateWidget(covariant PianoKeyboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final active = widget.activeMidi;
    if (active != null) _touch(active);
    if (widget.lowestMidi != oldWidget.lowestMidi || widget.highestMidi != oldWidget.highestMidi) {
      _intro.forward(from: _hasRange && oldWidget.lowestMidi != null ? 0.7 : 0);
    }
    _syncPulse();
  }

  void _touch(int midi) {
    _glow[midi] = 1.0;
    _ticker ??= createTicker(_onTick);
    if (!_ticker!.isActive) {
      _last = Duration.zero;
      _ticker!.start();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _glow.updateAll((_, v) => v - dt / _glowLife);
    _glow.removeWhere((_, v) => v <= 0);
    _version++;
    if (_glow.isEmpty) _ticker!.stop();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _autoplay?.cancel();
    _ticker?.dispose();
    _intro.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: Listenable.merge([_intro, _pulse]),
          builder: (context, _) => CustomPaint(
            painter: _PianoPainter(
              start: widget.startMidi,
              end: widget.endMidi,
              low: widget.lowestMidi,
              high: widget.highestMidi,
              glow: Map.of(_glow),
              version: _version,
              intro: _intro.value,
              markers: widget.showRangeMarkers && _hasRange,
              target: widget.targetMidi,
              pulse: 1 - AppMotion.attack.transform(_pulse.value),
              zones: widget.zones,
              rainbow: widget.autoplay,
            ),
          ),
        ),
      ),
    );
  }
}

class _PianoPainter extends CustomPainter {
  _PianoPainter({
    required this.start,
    required this.end,
    required this.low,
    required this.high,
    required this.glow,
    required this.version,
    required this.intro,
    required this.markers,
    required this.target,
    required this.pulse,
    required this.zones,
    this.rainbow = false,
  });

  final int start;
  final int end;
  final int? low;
  final int? high;
  final Map<int, double> glow;
  final int version;
  final double intro;
  final bool markers;
  final int? target;
  final double pulse;
  final List<PianoZone> zones;

  /// Cada nota que suena brilla con su propio color (modo que toca solo).
  final bool rainbow;
  static const _rainbow = [AppColors.pink, AppColors.amber, AppColors.aqua, AppColors.blue, AppColors.violet];
  Color _glowColor(int m) => rainbow ? _rainbow[(m % 12) % _rainbow.length] : AppColors.aqua;

  static const _whiteBase = Color(0xFF1C2238);
  static const _blackBase = Color(0xFF080B16);

  bool get _hasRange => low != null && high != null;

  double _lit(int m) {
    if (!_hasRange || m < low! || m > high!) return 0;
    final rel = (m - low!) / math.max(1, high! - low!);
    return (intro * 1.4 - rel * 0.4).clamp(0.0, 1.0);
  }

  Color _rangeColor(int m) =>
      Color.lerp(AppColors.flat, AppColors.sharp, ((m - low!) / math.max(1, high! - low!)).clamp(0.0, 1.0))!;

  @override
  void paint(Canvas canvas, Size size) {
    final whites = <int>[
      for (var m = start; m <= end; m++)
        if (!_blackPitchClasses.contains(m % 12)) m,
    ];
    if (whites.isEmpty) return;
    final whiteIndex = {for (var i = 0; i < whites.length; i++) whites[i]: i};
    final keysHeight = size.height - (markers ? _markerAreaHeight : 0) - (zones.isEmpty ? 0 : _zoneAreaHeight);
    final w = size.width / whites.length;
    const gap = 1.2;
    final blackW = w * 0.62;
    final blackH = keysHeight * 0.62;

    Rect whiteRect(int m) => Rect.fromLTWH(whiteIndex[m]! * w + gap / 2, 0, w - gap, keysHeight);
    Rect? blackRect(int m) {
      final prev = whiteIndex[m - 1];
      if (prev == null) return null;
      return Rect.fromLTWH((prev + 1) * w - blackW / 2, 0, blackW, blackH);
    }

    RRect roundedBottom(Rect r, double radius) =>
        RRect.fromRectAndCorners(r, bottomLeft: Radius.circular(radius), bottomRight: Radius.circular(radius));

    Paint keyPaint(Rect r, Color base) => Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(base, Colors.white, 0.10)!, base, Color.lerp(base, Colors.black, 0.14)!],
      ).createShader(r);

    // Teclas blancas.
    for (final m in whites) {
      final r = whiteRect(m);
      var base = _whiteBase;
      final lit = _lit(m);
      if (lit > 0) base = Color.lerp(base, _rangeColor(m), lit)!;
      final g = glow[m] ?? 0;
      if (g > 0) {
        final lit = rainbow ? Color.lerp(_glowColor(m), Colors.white, 0.35)! : const Color(0xFFDFFBF6);
        base = Color.lerp(base, lit, g.clamp(0.0, 1.0))!;
      }
      canvas.drawRRect(roundedBottom(r, 6), keyPaint(r, base));
    }

    // Teclas negras (encima).
    for (var m = start; m <= end; m++) {
      if (!_blackPitchClasses.contains(m % 12)) continue;
      final r = blackRect(m);
      if (r == null) continue;
      var base = _blackBase;
      final lit = _lit(m);
      if (lit > 0) base = Color.lerp(base, _rangeColor(m), 0.55 * lit)!;
      final g = glow[m] ?? 0;
      if (g > 0) base = Color.lerp(base, _glowColor(m), 0.85 * g.clamp(0.0, 1.0))!;
      canvas.drawRRect(roundedBottom(r, 4), keyPaint(r, base));
    }

    // Halo de las notas en vivo.
    for (final entry in glow.entries) {
      final m = entry.key;
      final g = entry.value.clamp(0.0, 1.0);
      final isBlack = _blackPitchClasses.contains(m % 12);
      final r = isBlack ? blackRect(m) : (whiteIndex.containsKey(m) ? whiteRect(m) : null);
      if (r == null) continue;
      canvas.drawRRect(
        roundedBottom(r, 6).inflate(3),
        Paint()
          ..color = _glowColor(m).withValues(alpha: 0.6 * g)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12)
          ..blendMode = BlendMode.plus,
      );
    }

    // Nota objetivo: contorno violeta que late a tempo.
    final t = target;
    if (t != null) {
      final isBlack = _blackPitchClasses.contains(t % 12);
      final r = isBlack ? blackRect(t) : (whiteIndex.containsKey(t) ? whiteRect(t) : null);
      if (r != null) {
        final rr = roundedBottom(r, isBlack ? 4 : 6);
        canvas.drawRRect(
          rr.inflate(2 + 3 * pulse),
          Paint()
            ..color = AppColors.violet.withValues(alpha: 0.35 + 0.35 * pulse)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
        );
        canvas.drawRRect(rr, Paint()..color = AppColors.violet.withValues(alpha: 0.28 + 0.22 * pulse));
        canvas.drawRRect(
          rr.deflate(0.8),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Color.lerp(AppColors.violet, Colors.white, 0.3 + 0.5 * pulse)!,
        );
      }
    }

    // Franjas de registro bajo las teclas.
    if (zones.isNotEmpty) {
      final y = keysHeight + 7;
      for (final z in zones) {
        Rect? rectFor(int m) {
          final isBlack = _blackPitchClasses.contains(m % 12);
          return isBlack ? blackRect(m) : (whiteIndex.containsKey(m) ? whiteRect(m) : null);
        }

        final a = rectFor(z.low.clamp(start, end));
        final b = rectFor(z.high.clamp(start, end));
        if (a == null || b == null) continue;
        final bar = Rect.fromLTRB(a.left, y, b.right, y + 5);
        canvas.drawRRect(
          RRect.fromRectAndRadius(bar, const Radius.circular(3)),
          Paint()..color = z.color.withValues(alpha: 0.85 * intro.clamp(0.0, 1.0)),
        );
        _label(canvas, z.label, Offset(bar.center.dx, y + 13), z.color, 8.5);
      }
    }

    // Etiquetas de cada Do.
    for (final m in whites) {
      if (m % 12 != 0) continue;
      final r = whiteRect(m);
      _label(canvas, 'C${m ~/ 12 - 1}', Offset(r.center.dx, r.bottom - 12), AppColors.textTertiary, 8);
    }

    // Marcadores del rango (bajo las teclas).
    if (markers && _hasRange) {
      final markerTop = keysHeight + (zones.isEmpty ? 0 : _zoneAreaHeight);
      _marker(canvas, low!, whiteIndex, whiteRect, blackRect, markerTop, AppColors.flat);
      _marker(canvas, high!, whiteIndex, whiteRect, blackRect, markerTop, AppColors.sharp);
    }
  }

  void _marker(
    Canvas canvas,
    int m,
    Map<int, int> whiteIndex,
    Rect Function(int) whiteRect,
    Rect? Function(int) blackRect,
    double keysHeight,
    Color color,
  ) {
    final isBlack = _blackPitchClasses.contains(m % 12);
    final r = isBlack ? blackRect(m) : (whiteIndex.containsKey(m) ? whiteRect(m) : null);
    if (r == null) return;
    final x = r.center.dx;
    canvas.drawLine(
      Offset(x, keysHeight + 4),
      Offset(x, keysHeight + 11),
      Paint()
        ..color = color
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    const names = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
    _label(canvas, '${names[m % 12]}${m ~/ 12 - 1}', Offset(x, keysHeight + 19), color, 10);
  }

  void _label(Canvas canvas, String text, Offset center, Color color, double fontSize) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize, fontWeight: FontWeight.w600, letterSpacing: 0.6),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, center - Offset(painter.width / 2, painter.height / 2));
  }

  @override
  bool shouldRepaint(covariant _PianoPainter old) =>
      old.version != version ||
      old.target != target ||
      old.pulse != pulse ||
      old.zones != zones ||
      old.intro != intro ||
      old.low != low ||
      old.high != high ||
      old.start != start ||
      old.end != end;
}
