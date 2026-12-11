import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_spacing.dart';

/// Etiqueta chica con un punto en degradado + texto, para destacar un
/// valor (p.ej. "BARITONO") sin rellenar el texto entero de degradado
/// (eso lee como plantilla generica). El acento queda en el punto/borde,
/// no en el contenido.
class AccentTag extends StatelessWidget {
  const AccentTag({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 10, 4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.violet.withValues(alpha: 0.16), AppColors.blue.withValues(alpha: 0.16)],
        ),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.violet.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(gradient: AppColors.gradientPrimary, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: const Color(0xFFCFC2FF),
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
