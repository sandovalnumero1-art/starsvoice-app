import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/melody_session.dart';

const _solfege = ['DO', 'DO♯', 'RE', 'RE♯', 'MI', 'FA', 'FA♯', 'SOL', 'SOL♯', 'LA', 'LA♯', 'SI'];

/// Un color por nota, en tonos de estrella (pasteles luminosos): DO rosa,
/// RE durazno, MI oro, FA menta, SOL celeste, LA azul, SI lavanda.
const _noteColors = [
  Color(0xFFFF8FB1),
  Color(0xFFFF9F8A),
  Color(0xFFFFB98A),
  Color(0xFFFFD27A),
  Color(0xFFFFE98A),
  Color(0xFFB6F59A),
  Color(0xFF8AF0C6),
  Color(0xFF8AE6F5),
  Color(0xFF8AC8FF),
  Color(0xFF9AA8FF),
  Color(0xFFB79AFF),
  Color(0xFFE29AFF),
];

/// Nombre de la nota en solfeo (sin octava): DO, RE, MI...
String solfegeName(int midi) => _solfege[midi % 12];

/// Color propio de la nota.
Color noteColor(int midi) => _noteColors[midi % 12];

/// Color de tu voz: polvo de estrellas blanco-celeste.
const voiceLineColor = Color(0xFFBFF6FF);

/// Fraccion de la nota que hay que sostener afinado para "encenderla".
const _hitGoal = 0.6;

/// Estado vivo de la pista: un solo [ChangeNotifier] repinta la pista a la
/// frecuencia de la pantalla sin reconstruir widgets.
class MelodyLaneState extends ChangeNotifier {
  MelodySession? session;
  double nowMs = 0;
  final List<VoicePoint> trace = [];

  /// Color de cada nota ya juzgada (indice de segmento -> color).
  final Map<int, Color> judged = {};

  /// Milisegundos cantados afinado dentro de cada nota.
  final Map<int, double> hitMs = {};

  /// Estrellas encendidas: indice -> instante (para el estallido).
  final Map<int, double> bursts = {};

  /// Notas encendidas seguidas (en "ahora vos") y cuando subio por ultima vez.
  int streak = 0;
  double streakAt = -9999;
  final Set<int> _checked = {};

  double? _smooth;

  /// Rango visible: en canciones con mucho rango sigue (suave) a las notas
  /// cercanas para que cada nota tenga buena altura.
  double? viewLo, viewHi;

  void _updateView(double ms, {bool snap = false}) {
    final s = session;
    if (s == null || s.highMidi - s.lowMidi <= 14) {
      viewLo = viewHi = null;
      return;
    }
    var lo = 999, hi = -999;
    for (final sg in s.segments) {
      if (sg.end < ms - 1800) continue;
      if (sg.start > ms + 4000) break;
      lo = math.min(lo, sg.midi);
      hi = math.max(hi, sg.midi);
    }
    if (lo > hi) return;
    final k = snap || viewLo == null ? 1.0 : 0.05;
    viewLo = viewLo == null ? lo.toDouble() : viewLo! + (lo - viewLo!) * k;
    viewHi = viewHi == null ? hi.toDouble() : viewHi! + (hi - viewHi!) * k;
  }

  void setSession(MelodySession s) {
    session = s;
    viewLo = viewHi = null;
    _updateView(0, snap: true);
    nowMs = 0;
    trace.clear();
    judged.clear();
    hitMs.clear();
    bursts.clear();
    _checked.clear();
    streak = 0;
    streakAt = -9999;
    _smooth = null;
    notifyListeners();
  }

  void tick(double ms) {
    nowMs = ms;
    _updateView(ms);
    final s = session;
    if (s != null) {
      for (var i = 0; i < s.segments.length; i++) {
        final sg = s.segments[i];
        if (sg.start > ms) break;
        if (_checked.contains(i) || sg.end + voiceLatencyMs + 40 > ms) continue;
        _checked.add(i);
        if (!s.rounds[sg.round].guided && !bursts.containsKey(i)) streak = 0;
      }
    }
    notifyListeners();
  }

  /// Agrega una lectura de voz (suavizada para dibujar) y suma tiempo
  /// afinado a la nota que suena.
  void addVoice(double t, double midi) {
    final last = trace.isEmpty ? null : trace.last;
    final prev = _smooth;
    _smooth = prev == null || (midi - prev).abs() > 1.2 ? midi : prev + (midi - prev) * 0.55;
    trace.add((t, _smooth!));
    if (trace.length > 3000) trace.removeRange(0, 1000);

    final s = session;
    if (s == null || last == null) return;
    final seg = s.segmentAt(t - voiceLatencyMs);
    if (seg == null) return;
    final sg = s.segments[seg];
    if (s.rounds[sg.round].guided) return;
    final dt = (t - last.$1).clamp(0.0, 40.0);
    if ((midi - sg.midi).abs() <= 0.4) {
      final total = (hitMs[seg] ?? 0) + dt;
      hitMs[seg] = total;
      if (!bursts.containsKey(seg) && total >= (sg.end - sg.start) * _hitGoal) {
        bursts[seg] = nowMs;
        streak++;
        streakAt = nowMs;
      }
    }
  }

  void markJudged(Map<int, Color> colors) {
    judged.addAll(colors);
    notifyListeners();
  }
}

/// Pista "cielo de estrellas" (el estilo propio de StarsVoice): cada nota es
/// una estrella con su estela de luz, la melodia forma una constelacion, la
/// guia es una estrella fugaz y tu voz deja polvo de estrellas. Al afinar,
/// la estrella se enciende y estalla.
///
/// Rendimiento: sin desenfoques (MaskFilter) — todos los brillos son
/// degradados radiales, que la GPU dibuja gratis — y los textos se
/// preparan una sola vez. Asi va a la frecuencia de la pantalla.
class MelodyLane extends StatelessWidget {
  const MelodyLane({super.key, required this.state, required this.color, this.showVoice = true});

  final MelodyLaneState state;

  /// Color de la fase: luz de luna (escuchá) o dorado (ahora vos).
  final Color color;

  /// Si se dibuja la estela de tu voz (no mientras se escucha).
  final bool showVoice;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: color),
        duration: const Duration(milliseconds: 700),
        builder: (context, c, _) =>
            CustomPaint(painter: _SkyPainter(state, c ?? color, showVoice), size: Size.infinite),
      ),
    );
  }
}

/// Textos ya medidos, reutilizados cuadro a cuadro.
final _textCache = <String, TextPainter>{};

TextPainter _label(String text, Color color, double size, {bool bold = true}) {
  final key = '$text|${color.toARGB32()}|$size|$bold';
  return _textCache.putIfAbsent(key, () {
    if (_textCache.length > 300) _textCache.clear();
    return TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          letterSpacing: 1.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  });
}

/// Brillo suave (sin blur): circulo con degradado radial.
void _glow(Canvas canvas, Offset c, double r, Color color, double alpha) {
  if (alpha <= 0 || r <= 0) return;
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..shader = RadialGradient(
        colors: [color.withValues(alpha: alpha), color.withValues(alpha: alpha * 0.35), color.withValues(alpha: 0)],
        stops: const [0, 0.4, 1],
      ).createShader(Rect.fromCircle(center: c, radius: r)),
  );
}

/// Estrella de cuatro puntas (destello).
Path _sparkle(Offset c, double r, double rot) {
  final p = Path();
  for (var k = 0; k < 8; k++) {
    final a = rot + k * math.pi / 4;
    final rr = k.isEven ? r : r * 0.28;
    final pt = c + Offset(math.cos(a), math.sin(a)) * rr;
    k == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
  }
  return p..close();
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.s, this.color, this.showVoice) : super(repaint: s);
  final MelodyLaneState s;
  final Color color;
  final bool showVoice;

  static const _gutter = 34.0;
  static const _windowMs = 5600.0;
  static const _ballFrac = 0.30;

  @override
  void paint(Canvas canvas, Size size) {
    final session = s.session;
    if (session == null) return;
    final now = s.nowMs;
    final plotW = size.width - _gutter;
    final ballX = _gutter + plotW * _ballFrac;
    var lo = (s.viewLo ?? session.lowMidi.toDouble()) - 2.5;
    var hi = (s.viewHi ?? session.highMidi.toDouble()) + 2.5;
    if (hi - lo < 10) {
      final mid = (hi + lo) / 2;
      lo = mid - 5;
      hi = mid + 5;
    }
    const top = 14.0, bottom = 14.0;
    final rowH = (size.height - top - bottom) / (hi - lo);
    double y(double midi) => top + (hi - midi) * rowH;
    double x(double t) => ballX + (t - now) / _windowMs * plotW;
    final tFrom = now - _windowMs * _ballFrac;
    final tTo = now + _windowMs * (1 - _ballFrac);

    final curIdx = session.segmentAt(now);
    final cur = curIdx == null ? null : session.segments[curIdx];
    final ball = Offset(ballX, y(session.guideAt(now)));
    final lightMidi = cur?.midi ?? _nextMidi(session, now) ?? 60;
    final light = Color.lerp(noteColor(lightMidi), color, 0.3)!;

    // 1) Nebulosa: dos nubes grandes que derivan despacio; la principal toma
    //    el color de la nota que suena.
    final n1 = Offset(ballX + math.sin(now / 5200) * 40, ball.dy + math.cos(now / 6100) * 20);
    _glow(canvas, n1, size.height * 0.95, light, 0.20);
    final n2 = Offset(size.width * 0.82 + math.cos(now / 7300) * 30, size.height * 0.3 + math.sin(now / 4800) * 25);
    _glow(canvas, n2, size.height * 0.8, color, 0.12);

    // 2) Estrellas de fondo en tres capas (parallax) que titilan.
    final star = Paint();
    for (var k = 0; k < 54; k++) {
      final rnd = math.Random(k * 7919 + 13);
      final layer = k % 3; // 0 lejos, 2 cerca
      final speed = 0.006 + 0.012 * layer;
      var px = (rnd.nextDouble() * size.width - now * speed) % size.width;
      if (px < 0) px += size.width;
      final py = rnd.nextDouble() * size.height;
      final tw = 0.55 + 0.45 * math.sin(now / (380 + 420 * rnd.nextDouble()) + k * 1.7);
      star.color = Colors.white.withValues(alpha: (0.18 + 0.22 * layer) * tw);
      canvas.drawCircle(Offset(px, py), 0.5 + 0.55 * layer, star);
    }

    // 3) Carta celeste: lineas finas por nota, la actual mas visible.
    final grid = Paint()..strokeWidth = 1;
    final names = <int>{
      for (final sg in session.segments)
        if (sg.end > tFrom && sg.start < tTo) sg.midi,
    };
    for (final n in names) {
      final yy = y(n.toDouble());
      final active = cur?.midi == n;
      final c = noteColor(n);
      grid.color = c.withValues(alpha: active ? 0.22 : 0.06);
      canvas.drawLine(Offset(_gutter, yy), Offset(size.width, yy), grid);
      final tp = _label(solfegeName(n), active ? c : c.withValues(alpha: 0.55), active ? 10 : 8.5);
      if (active) _glow(canvas, Offset(_gutter / 2, yy), 18, c, 0.35);
      tp.paint(canvas, Offset((_gutter - tp.width) / 2, yy - tp.height / 2));
    }

    // 4) Cambio de tonalidad: un arco de luz con "+½".
    for (var r = 1; r < session.rounds.length; r++) {
      if (session.rounds[r].keyShift == session.rounds[r - 1].keyShift) continue;
      final xx = x(session.roundStarts[r] - session.gapBefore(r) / 2);
      if (xx < _gutter || xx > size.width) continue;
      final rect = Rect.fromLTWH(xx - 1, top, 2, size.height - top - bottom);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0.5), color.withValues(alpha: 0)],
          ).createShader(rect),
      );
      final tp = _label('+½', color, 11);
      _glow(canvas, Offset(xx, top + 8), 16, color, 0.4);
      tp.paint(canvas, Offset(xx - tp.width / 2, top + 8 - tp.height / 2));
    }

    // 5) Lineas de la constelacion entre notas seguidas de una misma vuelta.
    final dash = Paint()..strokeWidth = 1;
    for (var i = 0; i + 1 < session.segments.length; i++) {
      final a = session.segments[i], b = session.segments[i + 1];
      if (a.round != b.round || b.start - a.end > 1500 || b.start < tFrom - 300 || a.start > tTo + 300) continue;
      final p1 = Offset(x(a.end - 40), y(a.midi.toDouble()));
      final p2 = Offset(x(b.start + 40), y(b.midi.toDouble()));
      final upcoming = b.start > now;
      dash.color = Colors.white.withValues(alpha: upcoming ? 0.22 : 0.08);
      final d = p2 - p1;
      final len = d.distance;
      if (len < 2) continue;
      final dir = d / len;
      for (var t = 0.0; t < len; t += 6) {
        canvas.drawLine(p1 + dir * t, p1 + dir * math.min(len, t + 2.5), dash);
      }
    }

    // 6) Estelas de las notas (lo que dura cada una) y sus estrellas.
    for (var i = 0; i < session.segments.length; i++) {
      final sg = session.segments[i];
      if (sg.end < tFrom - 300 || sg.start > tTo + 300) continue;
      final yy = y(sg.midi.toDouble());
      final xa = x(sg.start + 40), xb = x(sg.end - 40);
      final judgedColor = s.judged[i];
      final isNow = i == curIdx;
      final past = sg.end <= now;
      final c = judgedColor ?? noteColor(sg.midi);
      final lit = s.bursts[i];
      final dim = past && judgedColor == null && lit == null;

      // Estela: banda de luz que se apaga hacia el final.
      final bandH = isNow ? 6.0 : 4.0;
      final band = Rect.fromLTRB(xa, yy - bandH / 2, xb, yy + bandH / 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(band, Radius.circular(bandH / 2)),
        Paint()
          ..shader = LinearGradient(
            colors: [
              c.withValues(alpha: dim ? 0.12 : (isNow ? 0.85 : 0.5)),
              c.withValues(alpha: dim ? 0.02 : 0.08),
            ],
          ).createShader(band),
      );
      // Relleno de luz de lo cantado afinado.
      final hit = s.hitMs[i] ?? 0;
      if (hit > 0 && judgedColor == null) {
        final frac = (hit / ((sg.end - sg.start) * _hitGoal)).clamp(0.0, 1.0);
        final fill = Rect.fromLTRB(xa, yy - bandH / 2 - 1, xa + (xb - xa) * frac, yy + bandH / 2 + 1);
        canvas.drawRRect(
          RRect.fromRectAndRadius(fill, Radius.circular(bandH)),
          Paint()
            ..shader = LinearGradient(colors: [c, Colors.white]).createShader(fill),
        );
        _glow(canvas, Offset(fill.right, yy), 14, Colors.white, 0.5);
      }

      // Estrella al comienzo de la nota.
      final pulse = isNow ? 0.5 + 0.5 * math.sin(now / 110) : 0.0;
      final litAge = lit == null ? 2.0 : (now - lit) / 600;
      final ignite = litAge < 1 ? 1 - litAge : 0.0;
      final r = (isNow ? 9.0 : 6.5) + 3 * pulse + 10 * ignite + (lit != null ? 2 : 0);
      final center = Offset(xa, yy);
      _glow(canvas, center, r * (isNow || lit != null ? 3.6 : 2.6), c, dim ? 0.12 : (isNow ? 0.75 : 0.45));
      canvas.drawPath(
        _sparkle(center, r, now / 2600 + i),
        Paint()..color = (lit != null ? Colors.white : Color.lerp(c, Colors.white, 0.45)!).withValues(alpha: dim ? 0.3 : 1),
      );
      canvas.drawCircle(center, r * 0.22, Paint()..color = Colors.white.withValues(alpha: dim ? 0.3 : 1));
    }

    // 7) Estela de la estrella fugaz (la guia ya recorrida): cola que se
    //    afina y se apaga hacia atras.
    const tail = 26;
    Offset? prevP;
    for (var k = tail; k >= 0; k--) {
      final t = now - k * 26;
      if (t < 0) continue;
      final p = Offset(x(t), y(session.guideAt(t)));
      if (prevP != null) {
        final f = 1 - k / tail;
        canvas.drawLine(
          prevP,
          p,
          Paint()
            ..color = Color.lerp(color, Colors.white, f * 0.7)!.withValues(alpha: 0.85 * f)
            ..strokeWidth = 1 + 5 * f * f
            ..strokeCap = StrokeCap.round,
        );
      }
      prevP = p;
    }
    // Guia mas vieja: linea finita que se desvanece.
    final old = Path();
    var started = false;
    for (var t = math.max(0.0, tFrom); t <= now - tail * 26; t += 18) {
      final p = Offset(x(t), y(session.guideAt(t)));
      started ? old.lineTo(p.dx, p.dy) : old.moveTo(p.dx, p.dy);
      started = true;
    }
    if (started) {
      canvas.drawPath(
        old,
        Paint()
          ..shader = LinearGradient(
            colors: [color.withValues(alpha: 0), color.withValues(alpha: 0.35)],
          ).createShader(Rect.fromLTRB(_gutter, 0, ballX, size.height))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    // 8) Tu voz: estela estelar. Una cinta de luz que se afina hacia
    //    atras (gruesa y brillante en la punta), dorada/blanca cuando estas
    //    afinado y fria cuando te desvias; en la punta, tu propia estrella
    //    que suelta chispas, con el desvio en cents al lado.
    if (showVoice && s.trace.isNotEmpty) {
      var first = 0, last = s.trace.length;
      while (first < last) {
        final mid = (first + last) >> 1;
        if (s.trace[mid].$1 - voiceLatencyMs < tFrom) {
          first = mid + 1;
        } else {
          last = mid;
        }
      }
      final pts = <(Offset, double, double)>[]; // punto, desvio (semitonos), t
      // Las lecturas van en orden de tiempo: la nota de cada una se busca
      // avanzando un puntero (no desde cero cada vez).
      var si = 0;
      final segs = session.segments;
      for (var k = first; k < s.trace.length; k++) {
        final p = s.trace[k];
        final t = p.$1 - voiceLatencyMs;
        while (si < segs.length && segs[si].end <= t) {
          si++;
        }
        final target = si < segs.length && segs[si].start <= t ? segs[si].midi : null;
        final dev = target == null ? 9.0 : p.$2 - target;
        pts.add((Offset(x(t), y(p.$2.clamp(lo - 1, hi + 1))), dev, p.$1));
      }
      const warm = Color(0xFFFFE6A8);
      final halo = Paint()..strokeCap = StrokeCap.round;
      final core = Paint()..strokeCap = StrokeCap.round;
      for (var k = 1; k < pts.length; k++) {
        final (p0, _, t0) = pts[k - 1];
        final (p1, dev, t1) = pts[k];
        if (t1 - t0 > 160) continue; // silencio: la cinta se corta
        final f = ((p1.dx - _gutter) / (ballX - _gutter)).clamp(0.0, 1.0);
        final ff = f * f;
        final inTune = dev.abs() <= 0.35;
        final near = (1 - (dev.abs() / 1.5)).clamp(0.0, 1.0);
        final c = inTune ? warm : Color.lerp(voiceLineColor, warm, near * 0.5)!;
        halo
          ..color = c.withValues(alpha: 0.16 * ff + 0.02)
          ..strokeWidth = 2 + 13 * ff;
        canvas.drawLine(p0, p1, halo);
        core
          ..color = Color.lerp(c, Colors.white, 0.55 * ff)!.withValues(alpha: 0.12 + 0.88 * ff)
          ..strokeWidth = 0.6 + 3.6 * ff;
        canvas.drawLine(p0, p1, core);
      }
      // Chispas que se desprenden de la cinta (titilan y caen un poco).
      final sp = Paint();
      for (var k = 0; k < pts.length; k += 4) {
        final (p, dev, _) = pts[k];
        final f = ((p.dx - _gutter) / (ballX - _gutter)).clamp(0.0, 1.0);
        if (f < 0.25) continue;
        final tw = 0.5 + 0.5 * math.sin(now / 80 + k * 2.1);
        final drift = Offset(math.sin(k * 1.7) * 3, (1 - f) * 7 + math.cos(k * 0.9) * 2);
        sp.color = (dev.abs() <= 0.35 ? warm : voiceLineColor).withValues(alpha: f * tw * 0.9);
        canvas.drawPath(_sparkle(p + drift, 1 + 2.2 * f * tw, k * 0.4), sp);
      }
      // Tu estrella en la punta (si estas cantando ahora).
      final (head, dev, ht) = pts.isEmpty ? (Offset.zero, 9.0, -1e9) : pts.last;
      if (s.nowMs + voiceLatencyMs - ht < 180 && head.dx > _gutter) {
        final inTune = dev.abs() <= 0.35;
        final c = inTune ? warm : voiceLineColor;
        _glow(canvas, head, 26, c, inTune ? 0.7 : 0.45);
        canvas.drawPath(_sparkle(head, inTune ? 12 : 9, -now / 900), Paint()..color = c);
        canvas.drawCircle(head, 3.2, Paint()..color = Colors.white);
        if (dev.abs() < 3) {
          final cents = (dev * 100 / 5).round() * 5;
          final txt = cents == 0 ? '0' : (cents > 0 ? '+$cents' : '−${cents.abs()}');
          final tc = cents.abs() <= 35
              ? const Color(0xFF8AF0A8)
              : (cents > 0 ? const Color(0xFFFFB38A) : const Color(0xFF8AC8FF));
          final tp = _label(txt, tc, 10.5);
          tp.paint(canvas, head + Offset(-tp.width - 12, 8));
        }
      }
    }

    // 9) Estallidos: anillo y chispas cuando se enciende una estrella.
    s.bursts.forEach((i, at) {
      final age = (now - at) / 750;
      if (age < 0 || age > 1) return;
      final sg = session.segments[i];
      final c = Offset(x(at), y(sg.midi.toDouble()));
      final nc = noteColor(sg.midi);
      final e = Curves.easeOutCubic.transform(age);
      canvas.drawCircle(
        c,
        8 + 34 * e,
        Paint()
          ..color = nc.withValues(alpha: 0.7 * (1 - age))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * (1 - age) + 0.5,
      );
      final sp = Paint();
      for (var k = 0; k < 12; k++) {
        final ang = k / 12 * 2 * math.pi + i;
        final p = c + Offset(math.cos(ang), math.sin(ang)) * (8 + (26 + (k % 3) * 9) * e);
        sp.color = Color.lerp(Colors.white, nc, age)!.withValues(alpha: 1 - age);
        canvas.drawPath(_sparkle(p, 4.5 * (1 - age) + 1, ang), sp);
      }
    });

    // 10) La estrella fugaz (bolita): halo, destello que gira y nucleo.
    final rot = now / 1800;
    _glow(canvas, ball, 34, light, 0.55);
    canvas.drawPath(_sparkle(ball, 16, rot), Paint()..color = light.withValues(alpha: 0.55));
    canvas.drawPath(_sparkle(ball, 11, -rot * 1.4 + math.pi / 4), Paint()..color = Colors.white.withValues(alpha: 0.7));
    canvas.drawCircle(ball, 5, Paint()..color = Colors.white);
    if (cur != null) {
      final k = ((now - cur.start) / 450).clamp(0.0, 1.0);
      if (k < 1) {
        canvas.drawCircle(
          ball,
          9 + 26 * k,
          Paint()
            ..color = light.withValues(alpha: 0.6 * (1 - k))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8,
        );
      }
    }
    final name = _label(solfegeName(lightMidi), light, 13);
    name.paint(canvas, ball + const Offset(15, -26));

    // 11) Racha de estrellas encendidas.
    if (s.streak >= 2) {
      final age = ((now - s.streakAt) / 380).clamp(0.0, 1.0);
      final scale = 1 + 0.4 * (1 - Curves.easeOutBack.transform(age)).abs();
      final tp = _label(t('RACHA ×{n}', {'n': s.streak}), const Color(0xFFFFE08A), 12);
      canvas.save();
      canvas.translate(size.width - 12 - tp.width * scale, size.height - 26);
      canvas.scale(scale);
      _glow(canvas, Offset(tp.width / 2, tp.height / 2), tp.width * 0.8, const Color(0xFFFFC46B), 0.25);
      tp.paint(canvas, Offset.zero);
      canvas.restore();
    }
  }

  int? _nextMidi(MelodySession session, double now) {
    for (final sg in session.segments) {
      if (sg.start >= now) return sg.midi;
    }
    return session.segments.isEmpty ? null : session.segments.last.midi;
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.color != color || old.s != s || old.showVoice != showVoice;
}
