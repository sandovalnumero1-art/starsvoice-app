import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

class _OnboardingPage {
  const _OnboardingPage(this.icon, this.title, this.subtitle);
  final IconData icon;
  final String title;
  final String subtitle;
}

const _pages = [
  _OnboardingPage(Icons.graphic_eq, 'Descubri tu voz', 'Analizamos tu voz para conocerte mejor.'),
  _OnboardingPage(Icons.piano, 'Conoce tu rango vocal', 'Medimos desde tu nota mas grave hasta la mas aguda.'),
  _OnboardingPage(Icons.tune, 'Mejora tu afinacion', 'Ejercicios guiados con feedback en tiempo real.'),
  _OnboardingPage(Icons.music_note, 'Entrena con canciones', 'Canta y recibi correcciones al instante.'),
  _OnboardingPage(Icons.insights, 'Observa tu progreso', 'Seguimiento de tu evolucion semana a semana.'),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_index == _pages.length - 1) {
      widget.onFinished();
      return;
    }
    _controller.nextPage(duration: AppMotion.normal, curve: AppMotion.curve);
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _index == _pages.length - 1;
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: Stack(
        children: [
          AmbientOrb(key: ValueKey(_index), color: AppColors.violet, top: -180, left: -100, size: 400, opacity: 0.28),
          const Positioned.fill(child: NoiseOverlay()),
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _pages.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (context, i) {
                      final page = _pages[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FadeSlideIn(
                              key: ValueKey('icon-$i'),
                              child: Container(
                                width: 96,
                                height: 96,
                                decoration: BoxDecoration(
                                  gradient: AppColors.gradientSurface,
                                  borderRadius: BorderRadius.circular(28),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.violet.withValues(alpha: 0.4),
                                      blurRadius: 40,
                                      offset: const Offset(0, 18),
                                    ),
                                  ],
                                ),
                                child: Icon(page.icon, size: 42, color: Colors.white),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xxl),
                            FadeSlideIn(
                              key: ValueKey('title-$i'),
                              delay: const Duration(milliseconds: 60),
                              child: Text(
                                t(page.title),
                                style: Theme.of(context).textTheme.headlineSmall,
                                textAlign: TextAlign.center,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            FadeSlideIn(
                              key: ValueKey('subtitle-$i'),
                              delay: const Duration(milliseconds: 100),
                              child: Text(
                                t(page.subtitle),
                                style: Theme.of(context).textTheme.bodyMedium,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    _pages.length,
                    (i) => AnimatedContainer(
                      duration: AppMotion.normal,
                      curve: AppMotion.curve,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _index ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        gradient: i == _index ? AppColors.gradientPrimary : null,
                        color: i == _index ? null : AppColors.outline,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: GradientButton(label: t(isLast ? 'COMENZAR ANALISIS VOCAL' : 'SIGUIENTE'), onPressed: _next),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
