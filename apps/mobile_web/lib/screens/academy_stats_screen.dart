import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/academy_catalog.dart';
import '../services/academy_log.dart';
import '../services/technique_academy.dart';
import '../widgets/tech_glyph.dart';

/// Progreso y estadisticas de la academia: nivel general, objetivo semanal,
/// evolucion medida de afinacion y ritmo, categorias y logros.
class AcademyStatsScreen extends StatefulWidget {
  const AcademyStatsScreen({super.key});

  @override
  State<AcademyStatsScreen> createState() => _AcademyStatsScreenState();
}

class _AcademyStatsScreenState extends State<AcademyStatsScreen> {
  AcademyStats? _s;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await AcademyLog.stats();
    if (mounted) setState(() => _s = s);
  }

  Future<void> _goal(int d) async {
    await AcademyLog.setWeeklyGoal(d);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final section = AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 2);
    final s = _s;
    return AuroraScaffold(
      title: t('Progreso y estadísticas'),
      eyebrow: t('Academia vocal'),
      accent: AppColors.amber,
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
              children: [
                PremiumCard(
                  accent: AppColors.amber,
                  sheen: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t('TU NIVEL'), style: AppTypography.mono(size: 10, color: AppColors.amber, letterSpacing: 2)),
                      const SizedBox(height: 4),
                      Text(t(academyTiers[s.tier]), style: AppTypography.serifItalic(size: 32, color: AppColors.textPrimary)),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          for (var i = 0; i < academyTiers.length; i++)
                            Expanded(
                              child: Container(
                                height: 6,
                                margin: const EdgeInsets.symmetric(horizontal: 2),
                                decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: AppColors.outline.withValues(alpha: 0.5)),
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: i < s.tier ? 1 : (i == s.tier ? s.tierProgress.clamp(0.04, 1.0) : 0),
                                  child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(3), color: AppColors.amber)),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(t(s.tierHint), style: text.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    _Num(value: '${s.exercises}', label: t('ejercicios')),
                    _Num(value: '${s.techniques}', label: t('técnicas')),
                    _Num(value: '${s.sessions}', label: t('días')),
                    _Num(value: '${s.minutes}', label: t('minutos')),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                PremiumCard(
                  child: Row(
                    children: [
                      SizedBox(
                        width: 64,
                        height: 64,
                        child: CustomPaint(
                          painter: _Ring((s.weekDays / s.weeklyGoal).clamp(0.0, 1.0), AppColors.aqua),
                          child: Center(child: Text('${s.weekDays}/${s.weeklyGoal}', style: AppTypography.mono(size: 13, color: Colors.white))),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t('OBJETIVO SEMANAL'), style: section),
                            const SizedBox(height: 2),
                            Text(t('{n} días de práctica por semana', {'n': s.weeklyGoal}), style: text.titleSmall),
                            Text(t('Mejor varios días cortos que uno largo.'), style: text.bodySmall),
                          ],
                        ),
                      ),
                      Column(
                        children: [
                          IconButton(visualDensity: VisualDensity.compact, onPressed: s.weeklyGoal < 7 ? () => _goal(s.weeklyGoal + 1) : null, icon: const Icon(Icons.arrow_upward, size: 18)),
                          IconButton(visualDensity: VisualDensity.compact, onPressed: s.weeklyGoal > 1 ? () => _goal(s.weeklyGoal - 1) : null, icon: const Icon(Icons.arrow_downward, size: 18)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(t('EVOLUCIÓN MEDIDA'), style: section),
                const SizedBox(height: 6),
                PremiumCard(
                  child: s.pitchTrend.length < 2
                      ? Text(t('Practicá al menos dos días para ver tu evolución de afinación y ritmo.'), style: text.bodySmall)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Spark(label: t('Afinación'), values: s.pitchTrend, color: AppColors.aqua),
                            const SizedBox(height: AppSpacing.md),
                            _Spark(label: t('Ritmo'), values: s.rhythmTrend, color: AppColors.violet),
                            const SizedBox(height: 6),
                            Text(t('Promedio por día de práctica (últimos 12).'), style: text.bodySmall?.copyWith(color: AppColors.textTertiary)),
                          ],
                        ),
                ),
                if (s.byCategory.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(t('POR CATEGORÍA (ÚLTIMO RESULTADO)'), style: section),
                  const SizedBox(height: 6),
                  for (final c in academyCategories)
                    if (s.byCategory[c.id] case final v?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            TechGlyph(c.glyph, size: 18, color: c.color),
                            const SizedBox(width: AppSpacing.sm),
                            SizedBox(width: 130, child: Text(t(c.name), style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(3),
                                child: LinearProgressIndicator(
                                  value: v / 100,
                                  minHeight: 6,
                                  backgroundColor: Colors.white.withValues(alpha: 0.06),
                                  valueColor: AlwaysStoppedAnimation(c.color),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text('$v%', style: AppTypography.mono(size: 11, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                ],
                const SizedBox(height: AppSpacing.md),
                Text(t('LOGROS'), style: section),
                const SizedBox(height: 6),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [for (final b in s.badges) _BadgeTile(b)],
                ),
                const SizedBox(height: AppSpacing.md),
                if (s.recent.isNotEmpty) ...[
                  Text(t('ÚLTIMAS PRÁCTICAS'), style: section),
                  const SizedBox(height: 6),
                  for (final e in s.recent)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              t(TechniqueAcademy.byId(e.tech)?.name ?? (e.tech.startsWith('oido') ? 'Entrenamiento auditivo' : e.tech)),
                              style: text.bodyMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            e.score == null ? t('guiado') : '${e.score}%',
                            style: AppTypography.mono(size: 11, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: AppSpacing.md),
                Text(
                  t('Los logros premian la constancia y el progreso medido, nunca el esfuerzo excesivo. Si algo duele, pará.'),
                  style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
                ),
              ],
            ),
    );
  }
}

class _Num extends StatelessWidget {
  const _Num({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.outline.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Text(value, style: AppTypography.mono(size: 20, color: Colors.white)),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );
}

class _Spark extends StatelessWidget {
  const _Spark({required this.label, required this.values, required this.color});
  final String label;
  final List<int> values;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 72, child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
      Expanded(child: SizedBox(height: 36, child: CustomPaint(painter: _SparkPainter(values, color)))),
      const SizedBox(width: AppSpacing.sm),
      Text(values.isEmpty ? '—' : '${values.last}%', style: AppTypography.mono(size: 12, color: color)),
    ],
  );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.v, this.color);
  final List<int> v;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (v.length < 2) return;
    Offset at(int i) => Offset(i * size.width / (v.length - 1), size.height - v[i].clamp(0, 100) / 100 * size.height);
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < v.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withValues(alpha: 0.3), color.withValues(alpha: 0)]).createShader(Offset.zero & size));
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color);
    canvas.drawCircle(at(v.length - 1), 3, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _SparkPainter o) => o.v != v;
}

class _Ring extends CustomPainter {
  _Ring(this.value, this.color);
  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - 4);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..color = color.withValues(alpha: 0.15));
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = color);
  }

  @override
  bool shouldRepaint(covariant _Ring o) => o.value != value;
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile(this.b);
  final AcademyBadge b;

  @override
  Widget build(BuildContext context) {
    final c = b.earned ? AppColors.amber : AppColors.outline;
    return Tooltip(
      message: t(b.detail),
      child: Container(
        width: 100,
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: c.withValues(alpha: b.earned ? 0.12 : 0.05),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: c.withValues(alpha: 0.5)),
        ),
        child: Column(
          children: [
            Opacity(opacity: b.earned ? 1 : 0.35, child: TechBadge(b.glyph, color: b.earned ? AppColors.amber : AppColors.textTertiary, size: 38, glow: b.earned)),
            const SizedBox(height: 6),
            Text(t(b.title), textAlign: TextAlign.center, maxLines: 2, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: b.earned ? AppColors.textPrimary : AppColors.textTertiary)),
          ],
        ),
      ),
    );
  }
}
