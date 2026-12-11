import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/technique_academy.dart';
import '../services/technique_analysis.dart';
import 'tech_glyph.dart';

/// Resultado de la tecnica en la academia: lo que se midio de verdad, las
/// correcciones, lo que no se pudo medir y como se adapta la proxima vez.
class TechniqueReportCard extends StatelessWidget {
  const TechniqueReportCard({super.key, required this.tech, required this.report, this.adapt, this.feedback = const [], this.curve});

  final Technique tech;
  final TechniqueReport report;

  /// Mensaje de adaptacion (ya traducido).
  final String? adapt;

  /// Correcciones nota por nota (texto base y argumentos).
  final List<(String, Map<String, Object?>)> feedback;

  /// Grafico de altura objetivo vs. tu voz.
  final Widget? curve;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PremiumCard(
      accent: tech.color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TechBadge(tech.id, color: tech.color, size: 30, glow: false),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  t('ANÁLISIS · {tecnica}', {'tecnica': t(tech.name).toUpperCase()}),
                  style: AppTypography.mono(size: 9.5, color: tech.color, letterSpacing: 2),
                ),
              ),
            ],
          ),
          if (curve != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(t('TU VOZ VS. LA NOTA OBJETIVO'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 2)),
            const SizedBox(height: 6),
            curve!,
            const SizedBox(height: 4),
            Text(
              t('Barras: notas objetivo (verde = afinada, color = arriba/abajo, rojo = no se escuchó). Línea: tu voz.'),
              style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
            ),
          ],
          if (feedback.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(t('NOTA POR NOTA'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 2)),
            for (final (msg, args) in feedback)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Container(width: 6, height: 6, decoration: BoxDecoration(color: tech.color, shape: BoxShape.circle)),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        t(msg, {for (final e in args.entries) e.key: e.value is String ? t(e.value! as String) : e.value}),
                        style: text.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (report.metrics.isNotEmpty) const SizedBox(height: AppSpacing.md),
          for (final m in report.metrics)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Icon(
                    m.ok == null ? Icons.help_outline : (m.ok! ? Icons.check_circle : Icons.help_outline),
                    size: 16,
                    color: m.ok == null ? AppColors.textSecondary : (m.ok! ? AppColors.success : AppColors.warning),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(t(m.label), style: text.bodyMedium)),
                  Text(t(m.value), style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          for (final tip in report.tips) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.tips_and_updates_outlined, size: 16, color: AppColors.aqua),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(t(tip), style: text.bodyMedium)),
              ],
            ),
          ],
          for (final n in report.notes) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(t(n), style: text.bodySmall?.copyWith(color: AppColors.textTertiary)),
          ],
          if (adapt != null) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: tech.color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.insights, size: 18, color: tech.color),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(adapt!, style: text.bodyMedium)),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Text(
            t('Si sentís dolor, molestia o ronquera, pará y descansá la voz.'),
            style: text.bodySmall?.copyWith(color: AppColors.textTertiary, fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }
}
