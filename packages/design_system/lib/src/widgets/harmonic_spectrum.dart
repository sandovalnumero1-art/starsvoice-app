import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_typography.dart';

/// Barras con la energia de cada armonico de la voz (H1 = fundamental,
/// H2, H3...). Valores en dB relativos al armonico mas fuerte (0 dB).
/// Se anima solo al cambiar los valores (en vivo o de un resultado).
class HarmonicSpectrum extends StatelessWidget {
  const HarmonicSpectrum({
    super.key,
    required this.amplitudesDb,
    this.count = 12,
    this.height = 96,
    this.floorDb = -48,
  });

  final List<double> amplitudesDb;
  final int count;
  final double height;

  /// Nivel que se dibuja como barra vacia.
  final double floorDb;

  @override
  Widget build(BuildContext context) {
    const labelHeight = 16.0;
    final barMax = height - labelHeight - 4;
    return RepaintBoundary(
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var k = 0; k < count; k++) ...[
              if (k > 0) const SizedBox(width: 4),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOut,
                      height: 3 + (barMax - 3) * _fraction(k),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(3),
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Color.lerp(AppColors.violet, AppColors.aqua, k / count)!.withValues(alpha: 0.45),
                            Color.lerp(AppColors.violet, AppColors.aqua, k / count)!,
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Color.lerp(AppColors.violet, AppColors.aqua, k / count)!.withValues(alpha: 0.35),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: labelHeight,
                      child: Text('H${k + 1}', style: AppTypography.mono(size: 8, letterSpacing: 0.5)),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  double _fraction(int k) {
    if (k >= amplitudesDb.length) return 0;
    return ((amplitudesDb[k] - floorDb) / -floorDb).clamp(0.0, 1.0);
  }
}
