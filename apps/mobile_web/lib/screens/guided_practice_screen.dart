import 'dart:async';
import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/academy_log.dart';
import '../services/technique_academy.dart';
import '../widgets/tech_glyph.dart';

/// Practica guiada sin microfono (respiracion, postura, preparacion): un
/// circulo que crece al inspirar y se achica al exhalar, con temporizador.
/// No mide el aire ni el cuerpo: solo guia el ritmo. Se puede terminar en
/// cualquier momento.
class GuidedPracticeScreen extends StatefulWidget {
  const GuidedPracticeScreen({super.key, required this.tech, required this.exercise});
  final Technique tech;
  final TechExercise exercise;

  @override
  State<GuidedPracticeScreen> createState() => _GuidedPracticeScreenState();
}

class _GuidedPracticeScreenState extends State<GuidedPracticeScreen> with SingleTickerProviderStateMixin {
  late final _drill = widget.exercise.drill!;
  late final _glow = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  Timer? _timer;
  double _scale = 1.0;
  double _elapsed = 0;
  bool _running = false;
  bool _done = false;
  DateTime? _startedAt;

  double get _cycleSecs => _drill.phases.fold(0.0, (a, p) => a + p.seconds * _scale);
  double get _total => _cycleSecs * _drill.cycles;

  /// Fase actual, progreso dentro de ella (0-1) y numero de vuelta.
  (DrillPhase, double, int) get _now {
    final e = _elapsed.clamp(0.0, _total - 0.001);
    final cycle = (e / _cycleSecs).floor();
    var t = e - cycle * _cycleSecs;
    for (final p in _drill.phases) {
      final d = p.seconds * _scale;
      if (t < d) return (p, t / d, cycle);
      t -= d;
    }
    return (_drill.phases.last, 1, cycle);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _glow.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      setState(() => _running = false);
      return;
    }
    _startedAt ??= DateTime.now();
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!mounted) return;
      setState(() => _elapsed += 0.05);
      if (_elapsed >= _total) _finish();
    });
  }

  Future<void> _finish() async {
    _timer?.cancel();
    if (_done) return;
    setState(() {
      _running = false;
      _done = true;
    });
    final secs = _startedAt == null ? 0 : DateTime.now().difference(_startedAt!).inSeconds;
    if (secs >= 5) await AcademyLog.add(PracticeEntry(at: DateTime.now(), tech: widget.tech.id, secs: secs));
  }

  /// Tamano del circulo segun la fase (0.45 vacio - 1 lleno).
  double _size(DrillPhase p, double f) => switch (p.move) {
    DrillMove.inhale => 0.45 + 0.55 * Curves.easeInOut.transform(f),
    DrillMove.hold => 1.0,
    DrillMove.exhale => 1.0 - 0.55 * Curves.easeInOut.transform(f),
    DrillMove.sound => 0.78 + 0.06 * math.sin(f * math.pi * 10),
    DrillMove.move => 0.72,
    DrillMove.rest => 0.5,
  };

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tech = widget.tech;
    final (phase, f, cycle) = _now;
    final started = _elapsed > 0;
    final left = math.max(0, (phase.seconds * _scale * (1 - f)).ceil());
    final color = switch (phase.move) {
      DrillMove.inhale => AppColors.aqua,
      DrillMove.hold => AppColors.blue,
      DrillMove.exhale => AppColors.violet,
      DrillMove.sound => AppColors.pink,
      DrillMove.move => AppColors.amber,
      DrillMove.rest => AppColors.textTertiary,
    };
    return AuroraScaffold(
      title: t(widget.exercise.title),
      eyebrow: t(tech.name),
      accent: tech.color,
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
          children: [
            Text(t(widget.exercise.tip), style: text.bodyMedium?.copyWith(color: AppColors.textSecondary), textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              height: 260,
              child: AnimatedBuilder(
                animation: _glow,
                builder: (context, child) => CustomPaint(
                  painter: _BreathPainter(size: started ? _size(phase, f) : 0.6, color: _done ? AppColors.success : color, spin: _glow.value),
                  child: Center(
                    child: _done
                        ? const Icon(Icons.check_rounded, size: 56, color: Colors.white)
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(started ? '$left' : '', style: AppTypography.mono(size: 44, color: Colors.white)),
                              if (!started) TechGlyph(tech.id, size: 54),
                            ],
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AnimatedSwitcher(
              duration: AppMotion.normal,
              child: Text(
                _done ? t('Práctica completada') : (started ? t(phase.label) : t('Tocá EMPEZAR y seguí el círculo')),
                key: ValueKey(_done ? 'done' : phase.label),
                textAlign: TextAlign.center,
                style: text.titleLarge?.copyWith(color: _done ? AppColors.success : color),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _done
                  ? t('Esta práctica es guiada: la app no mide el aire ni el cuerpo. Si sentiste molestia, descansá.')
                  : t('Vuelta {a} de {b}', {'a': math.min(cycle + 1, _drill.cycles), 'b': _drill.cycles}),
              textAlign: TextAlign.center,
              style: text.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (_elapsed / _total).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: Colors.white.withValues(alpha: 0.08),
                valueColor: AlwaysStoppedAnimation(tech.color),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (!_done) ...[
              GradientButton(
                label: _running ? t('PAUSAR') : (started ? t('SEGUIR') : t('EMPEZAR')),
                icon: _running ? Icons.stop : Icons.play_arrow_rounded,
                onPressed: _toggle,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (started)
                OutlinedButton(onPressed: _finish, child: Text(t('Terminar acá')))
              else ...[
                Text(t('DURACIÓN DE CADA FASE'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 2)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final (v, l) in [(0.75, 'Más corta'), (1.0, 'Normal'), (1.25, 'Más larga'), (1.5, 'Muy larga')])
                      ChoiceChip(label: Text(t(l)), selected: _scale == v, onSelected: (_) => setState(() => _scale = v)),
                  ],
                ),
              ],
            ] else
              GradientButton(label: t('LISTO'), icon: Icons.check_rounded, onPressed: () => Navigator.of(context).pop(true)),
            const SizedBox(height: AppSpacing.lg),
            Text(t('FASES'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 2)),
            const SizedBox(height: 6),
            for (final p in _drill.phases)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: p == phase && started ? color : AppColors.outline),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: Text(t(p.label), style: text.bodyMedium)),
                    Text('${(p.seconds * _scale).round()} s', style: AppTypography.mono(size: 11, color: AppColors.textSecondary)),
                  ],
                ),
              ),
            if (tech.notMeasured != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(t(tech.notMeasured!), style: text.bodySmall?.copyWith(color: AppColors.textTertiary)),
            ],
          ],
        ),
      ),
    );
  }
}

class _BreathPainter extends CustomPainter {
  _BreathPainter({required this.size, required this.color, required this.spin});
  final double size;
  final Color color;
  final double spin;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final maxR = math.min(s.width, s.height) / 2 - 8;
    final r = maxR * size;
    // Guia del tamano maximo.
    canvas.drawCircle(c, maxR, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.white.withValues(alpha: 0.08));
    canvas.drawCircle(c, r + 18, Paint()
      ..color = color.withValues(alpha: 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.35),
          colors: [color.withValues(alpha: 0.65), color.withValues(alpha: 0.12)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final ring = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(ring, spin * math.pi * 2, math.pi * 1.2, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        transform: GradientRotation(spin * math.pi * 2),
        colors: [color.withValues(alpha: 0), color, Colors.white],
      ).createShader(ring));
  }

  @override
  bool shouldRepaint(covariant _BreathPainter o) => o.size != size || o.color != color || o.spin != spin;
}
