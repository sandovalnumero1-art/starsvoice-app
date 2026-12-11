import 'package:flutter/material.dart';

import '../app_colors.dart';
import '../app_spacing.dart';
import '../app_typography.dart';
import 'ambient_orb.dart';
import 'ambient_particles.dart';
import 'aurora_ribbons.dart';
import 'equalizer_bars.dart';
import 'gradient_title.dart';
import 'noise_overlay.dart';

/// Estructura de pantalla Aurora: fondo nocturno con luces ambiente, grano
/// y particulas, y un encabezado con boton de vidrio + etiqueta mono +
/// titulo serif. Reemplaza al AppBar generico de Material para que todas
/// las pantallas compartan la misma identidad.
class AuroraScaffold extends StatelessWidget {
  const AuroraScaffold({
    super.key,
    required this.title,
    required this.body,
    this.eyebrow = 'StarsVoice',
    this.showBack = true,
    this.trailing,
    this.accent = AppColors.violet,
    this.particles = true,
  });

  final String title;
  final String eyebrow;
  final Widget body;

  /// Muestra el boton de volver (solo si hay a donde volver).
  final bool showBack;
  final Widget? trailing;

  /// Color de la luz ambiente principal.
  final Color accent;
  final bool particles;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: Stack(
        children: [
          AmbientOrb(color: accent, top: -190, left: -120, size: 460, opacity: 0.5),
          const AmbientOrb(
            color: AppColors.blue,
            bottom: 60,
            right: -160,
            size: 340,
            opacity: 0.28,
            period: Duration(seconds: 22),
            delay: Duration(seconds: 3),
          ),
          const AmbientOrb(
            color: AppColors.pink,
            top: 260,
            right: -190,
            size: 300,
            opacity: 0.13,
            period: Duration(seconds: 26),
            delay: Duration(seconds: 8),
          ),
          Positioned(top: 0, left: 0, right: 0, child: AuroraRibbons(accent: accent)),
          const Positioned.fill(child: NoiseOverlay()),
          if (particles) const Positioned.fill(child: AmbientParticles(count: 7, notes: 3)),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AuroraHeader(title: title, eyebrow: eyebrow, showBack: showBack, trailing: trailing, accent: accent),
                Expanded(child: body),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Encabezado Aurora: boton de vidrio, etiqueta mono y titulo serif.
class AuroraHeader extends StatelessWidget {
  const AuroraHeader({
    super.key,
    required this.title,
    this.eyebrow = 'StarsVoice',
    this.showBack = true,
    this.trailing,
    this.accent = AppColors.violet,
  });

  final String title;
  final String eyebrow;
  final bool showBack;
  final Widget? trailing;

  /// Color de la seccion: tine la etiqueta y el final del titulo.
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final canPop = showBack && Navigator.of(context).canPop();
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.md),
      child: Row(
        children: [
          if (canPop) ...[
            GlassIconButton(icon: Icons.arrow_back, onTap: () => Navigator.of(context).maybePop()),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        eyebrow.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.mono(
                          size: 10,
                          letterSpacing: 3,
                          color: Color.lerp(accent, Colors.white, 0.35)!,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const EqualizerBars(bars: 4, height: 10, barWidth: 2.5),
                  ],
                ),
                const SizedBox(height: 2),
                GradientTitle(title, accent: accent, style: Theme.of(context).textTheme.headlineMedium),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Boton cuadrado de vidrio (volver, cerrar, girar camara...).
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({super.key, required this.icon, required this.onTap, this.size = 44});

  final IconData icon;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.045),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: 19, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}
