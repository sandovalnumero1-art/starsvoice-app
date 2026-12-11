import 'package:flutter/material.dart';

import '../app_motion.dart';
import '../app_typography.dart';

/// Numero grande y animado (cuenta desde 0 hasta [value] cuando aparece
/// o cambia) para resultados destacados: porcentajes, XP, puntajes.
class StatNumber extends StatelessWidget {
  const StatNumber({super.key, required this.value, this.suffix = '', this.decimals = 0, this.size = 44, this.color});

  final double value;
  final String suffix;
  final int decimals;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = AppTypography.statNumber(size: size, color: color ?? AppTypography.statNumber().color!);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: AppMotion.slow,
      curve: AppMotion.curve,
      builder: (context, animatedValue, _) {
        return Text('${animatedValue.toStringAsFixed(decimals)}$suffix', style: style);
      },
    );
  }
}
