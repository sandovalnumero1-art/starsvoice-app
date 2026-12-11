import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n.dart';

/// Mini tutorial de la primera vez: recorre las 5 pestañas, muestra para
/// qué sirve cada una y por dónde empezar. Se puede volver a ver desde
/// Perfil.
class AppTour {
  AppTour._();

  static const _key = 'app_tour_done_v1';

  /// Perfil lo pone en true para volver a mostrarlo.
  static final requested = ValueNotifier<bool>(false);

  static Future<bool> isDone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key) ?? false;
  }

  static Future<void> markDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }
}

class TourStep {
  const TourStep({required this.tab, required this.icon, required this.color, required this.title, required this.body, this.tip});

  /// Pestaña que se muestra detrás (null = bienvenida, sin resaltar nada).
  final int? tab;
  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final String? tip;
}

List<TourStep> tourSteps() => <TourStep>[
  TourStep(
    tab: null,
    icon: Icons.star,
    color: AppColors.violet,
    title: t('¡Bienvenido a StarsVoice!'),
    body: t('En un minuto te mostramos qué hay en cada parte de la app y por dónde empezar.'),
  ),
  TourStep(
    tab: 0,
    icon: Icons.home,
    color: AppColors.violet,
    title: t('Inicio: tu voz'),
    body: t('Acá vive tu tipo de voz y tu rango vocal, el ejercicio del día y tu coach personal.'),
    tip: t('Primer paso: tocá "Descubrí tu voz". Hablás unos segundos y cantás algunas notas; la app te dice qué voz tenés.'),
  ),
  TourStep(
    tab: 1,
    icon: Icons.fitness_center,
    color: AppColors.aqua,
    title: t('Entrenar: ejercicios'),
    body: t('Más de 80 ejercicios de afinación, respiración, intervalos, escalas y agilidad, con la afinación medida en vivo.'),
    tip: t('"Rutina de hoy" arma 5 ejercicios de tu nivel que cambian cada día. Con 10 minutos alcanza.'),
  ),
  TourStep(
    tab: 2,
    icon: Icons.mic,
    color: AppColors.pink,
    title: t('Cantar: canciones'),
    body: t('Cantá con karaoke y mirá nota por nota cómo afinaste. Podés grabarte en video con filtros y compartirlo.'),
    tip: t('"Temas para tu voz" te sugiere canciones que le quedan bien a tu tipo de voz y en qué tono empezarlas.'),
  ),
  TourStep(
    tab: 3,
    icon: Icons.insights,
    color: AppColors.amber,
    title: t('Progreso: tu evolución'),
    body: t('Tu racha de días, nivel, puntos y el historial de ejercicios y canciones para ver cuánto mejorás.'),
  ),
  TourStep(
    tab: 4,
    icon: Icons.person,
    color: AppColors.blue,
    title: t('Perfil: tus datos'),
    body: t('Tus datos de cantante, el idioma, la enciclopedia de voces y StarsVoice Pro: sin publicidad, coach y la carpeta de tus alumnos.'),
    tip: t('Si algo no te cierra, acá podés volver a ver este tutorial cuando quieras.'),
  ),
];

/// Capa que se pone encima del shell: oscurece la pantalla, deja un
/// foco sobre la pestaña del paso y muestra la tarjeta explicativa.
class AppTourOverlay extends StatefulWidget {
  const AppTourOverlay({super.key, required this.onTabChanged, required this.onFinished});

  final ValueChanged<int> onTabChanged;
  final VoidCallback onFinished;

  @override
  State<AppTourOverlay> createState() => _AppTourOverlayState();
}

class _AppTourOverlayState extends State<AppTourOverlay> {
  int _i = 0;

  late final List<TourStep> _steps = tourSteps();
  TourStep get _step => _steps[_i];

  void _go(int i) {
    if (i >= _steps.length) {
      widget.onTabChanged(0);
      widget.onFinished();
      return;
    }
    setState(() => _i = i);
    final tab = _steps[i].tab;
    if (tab != null) widget.onTabChanged(tab);
  }

  @override
  Widget build(BuildContext context) {
    final step = _step;
    final size = MediaQuery.sizeOf(context);
    final inset = MediaQuery.paddingOf(context).bottom;
    // Geometría de GlassNavBar: margen lateral 14, alto 70, margen inferior.
    final barBottom = inset > 0 ? inset + 8 : 18.0;
    final slotW = (size.width - 28) / 5;
    final tab = step.tab;
    final last = _i == _steps.length - 1;

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // Oscurece todo menos la pestaña del paso.
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _SpotlightPainter(
                  hole: tab == null
                      ? null
                      : RRect.fromRectAndRadius(
                          Rect.fromLTWH(14 + slotW * tab, size.height - barBottom - 70, slotW, 70),
                          const Radius.circular(22),
                        ),
                  color: step.color,
                ),
              ),
            ),
          ),
          // Bloquea toques al contenido de atrás.
          const Positioned.fill(child: AbsorbPointer(child: SizedBox.expand())),
          Positioned(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            bottom: barBottom + 70 + AppSpacing.lg,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(anim),
                  child: child,
                ),
              ),
              child: PremiumCard(
                key: ValueKey(_i),
                elevated: true,
                halo: true,
                accent: step.color,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(colors: [step.color, step.color.withValues(alpha: 0.55)]),
                            boxShadow: [BoxShadow(color: step.color.withValues(alpha: 0.5), blurRadius: 18)],
                          ),
                          child: Icon(step.icon, color: Colors.black87, size: 24),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(child: Text(step.title, style: Theme.of(context).textTheme.titleLarge)),
                        Text(
                          '${_i + 1}/${_steps.length}',
                          style: AppTypography.mono(size: 11, color: AppColors.textTertiary),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(step.body, style: Theme.of(context).textTheme.bodyMedium),
                    if (step.tip != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: step.color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: step.color.withValues(alpha: 0.35)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.tips_and_updates_outlined, size: 16, color: step.color),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(child: Text(step.tip!, style: Theme.of(context).textTheme.bodySmall)),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        for (var k = 0; k < _steps.length; k++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.only(right: 5),
                            width: k == _i ? 18 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: k == _i ? step.color : AppColors.outline,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        const Spacer(),
                        if (!last)
                          TextButton(onPressed: () => _go(_steps.length), child: Text(t('Saltar'))),
                        const SizedBox(width: AppSpacing.xs),
                        FilledButton(
                          onPressed: () => _go(_i + 1),
                          style: FilledButton.styleFrom(backgroundColor: step.color, foregroundColor: Colors.black87),
                          child: Text(last ? t('¡EMPEZAR!') : t('SIGUIENTE')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter({required this.hole, required this.color});
  final RRect? hole;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final dim = Paint()..color = Colors.black.withValues(alpha: 0.72);
    if (hole == null) {
      canvas.drawPath(full, dim);
      return;
    }
    final cut = Path()..addRRect(hole!);
    canvas.drawPath(Path.combine(PathOperation.difference, full, cut), dim);
    canvas.drawRRect(
      hole!.inflate(3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 10),
    );
    canvas.drawRRect(
      hole!.inflate(3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) => old.hole != hole || old.color != color;
}
