import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_motion.dart';
import '../app_spacing.dart';

/// Barra "BAJO <- ● -> ALTO" para feedback de afinacion en vivo.
/// Nunca depende solo del color: siempre acompana con texto.
class TuningIndicator extends StatelessWidget {
  const TuningIndicator({super.key, required this.centsOff, this.inTuneThreshold = 10});

  /// Desvio en cents respecto de la nota objetivo. Negativo = grave.
  final double centsOff;
  final double inTuneThreshold;

  @override
  Widget build(BuildContext context) {
    final clamped = centsOff.clamp(-50, 50);
    final fraction = (clamped + 50) / 100;
    final inTune = centsOff.abs() <= inTuneThreshold;
    final color = inTune ? AppColors.success : (centsOff > 0 ? AppColors.sharp : AppColors.flat);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 260,
          height: 28,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outline,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              Container(width: 2, height: 16, color: AppColors.textTertiary),
              AnimatedAlign(
                duration: AppMotion.normal,
                curve: AppMotion.curve,
                alignment: Alignment(fraction * 2 - 1, 0),
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 12)],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              inTune ? Icons.check_circle : (centsOff > 0 ? Icons.arrow_upward : Icons.arrow_downward),
              color: color,
              size: 16,
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              inTune ? 'Afinado' : (centsOff > 0 ? 'Un poco alto' : 'Un poco bajo'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
            ),
          ],
        ),
      ],
    );
  }
}
