import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../services/melody_session.dart';

/// Altura objetivo (barras, color segun el resultado de cada nota) y la
/// curva de tu voz, una vuelta "tu turno" al lado de la otra.
class PitchCurveChart extends StatelessWidget {
  const PitchCurveChart({super.key, required this.segments, required this.results, required this.voice, this.height = 150});
  final List<MelodySegment> segments;
  final List<NoteAttemptResult> results;
  final List<VoicePoint> voice;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(painter: _CurvePainter(segments, results, voice)),
  );
}

class _CurvePainter extends CustomPainter {
  _CurvePainter(this.segments, this.results, this.voice);
  final List<MelodySegment> segments;
  final List<NoteAttemptResult> results;
  final List<VoicePoint> voice;

  static const _colors = {
    NoteJudgement.correct: AppColors.success,
    NoteJudgement.sharp: AppColors.sharp,
    NoteJudgement.flat: AppColors.flat,
    NoteJudgement.missed: AppColors.error,
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (segments.isEmpty) return;
    final rounds = <int, List<int>>{};
    for (var i = 0; i < segments.length; i++) {
      rounds.putIfAbsent(segments[i].round, () => []).add(i);
    }
    final lo = segments.map((s) => s.midi).reduce(math.min) - 2.5;
    final hi = segments.map((s) => s.midi).reduce(math.max) + 2.5;
    double y(double m) => size.height - (m - lo) / (hi - lo) * size.height;

    // Lineas de referencia cada 2 semitonos.
    final grid = Paint()..color = Colors.white.withValues(alpha: 0.05);
    for (var m = lo.ceil(); m <= hi; m += 2) {
      canvas.drawLine(Offset(0, y(m.toDouble())), Offset(size.width, y(m.toDouble())), grid);
    }

    const gap = 10.0;
    final w = (size.width - gap * (rounds.length - 1)) / rounds.length;
    var x0 = 0.0;
    for (final idx in rounds.values) {
      final t0 = segments[idx.first].start - 120, t1 = segments[idx.last].end + 120;
      double x(double t) => x0 + (t - t0) / (t1 - t0) * w;
      for (final i in idx) {
        final s = segments[i];
        final c = i < results.length ? _colors[results[i].judgement]! : AppColors.textSecondary;
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTRB(x(s.start), y(s.midi + 0.35), x(s.end) - 1.5, y(s.midi - 0.35)), const Radius.circular(3)),
          Paint()..color = c.withValues(alpha: 0.30),
        );
      }
      // Voz (plegada a la octava de la nota objetivo, sin la latencia).
      final path = Path();
      var open = false;
      double? lastT;
      for (final (t0v, m) in voice) {
        final t = t0v - voiceLatencyMs;
        if (t < t0 || t > t1) continue;
        MelodySegment? seg;
        for (final i in idx) {
          if (t >= segments[i].start - 120 && t <= segments[i].end + 60) seg = segments[i];
        }
        if (seg == null) {
          open = false;
          continue;
        }
        final folded = NoteJudge.foldToTarget(m, seg.midi).clamp(lo, hi);
        final p = Offset(x(t), y(folded));
        if (!open || (lastT != null && t - lastT > 120)) {
          path.moveTo(p.dx, p.dy);
          open = true;
        } else {
          path.lineTo(p.dx, p.dy);
        }
        lastT = t;
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white.withValues(alpha: 0.9),
      );
      x0 += w + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _CurvePainter o) => o.voice.length != voice.length || o.segments != segments;
}
