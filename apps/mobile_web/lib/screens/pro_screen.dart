import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/pro_status.dart';
import 'checkout_screen.dart';
import 'coach_screen.dart';
import 'students_screen.dart';

/// VOICEA Pro: un solo plan, USD 1,80 por mes por Google Play. Quita la
/// publicidad, deja grabar sin marca de agua y abre el coach personal.
class ProScreen extends StatefulWidget {
  const ProScreen({super.key, required this.authService, required this.repositories});

  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends State<ProScreen> {
  String _price = ProStatus.store('USD 1,80');

  @override
  void initState() {
    super.initState();
    ProStatus.product().then((details) {
      if (details != null && mounted) setState(() => _price = details.price);
    });
  }

  void _snack(String text) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(t(text))));

  void _subscribe() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            CheckoutScreen(authService: widget.authService, repositories: widget.repositories, price: _price),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuroraScaffold(
      title: 'StarsVoice Pro',
      eyebrow: t('Un solo plan'),
      accent: AppColors.amber,
      body: ValueListenableBuilder<bool>(
        valueListenable: ProStatus.active,
        builder: (context, pro, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            FadeSlideIn(
              child: PremiumCard(
                elevated: true,
                halo: true,
                accent: AppColors.amber,
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                  children: [
                    if (!pro)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: AppColors.gradientWarm,
                        ),
                        child: Text(
                          t('EL PLAN COMPLETO'),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: Color(0xFF1A0712)),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.md),
                    const EqualizerBars(height: 22, bars: 7, barWidth: 4),
                    const SizedBox(height: AppSpacing.md),
                    GradientTitle(
                      pro ? t('Sos Pro') : t('Cantá sin límites'),
                      accent: AppColors.amber,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (!pro) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(_price, style: AppTypography.statNumber(size: 48, color: Colors.white)),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8, left: 4),
                            child: Text(t('/ mes'), style: Theme.of(context).textTheme.titleMedium),
                          ),
                        ],
                      ),
                      Text(t('Cancelás cuando quieras'), style: Theme.of(context).textTheme.bodySmall),
                    ] else
                      Text(
                        t('Gracias por apoyar StarsVoice. Tenés todo desbloqueado.'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                  ],
                ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const FadeSlideIn(
              delay: Duration(milliseconds: 60),
              child: _Benefit(
                icon: Icons.block,
                color: AppColors.pink,
                title: 'Sin publicidad',
                text: 'Ni anuncios al terminar un ejercicio ni al cantar.',
              ),
            ),
            const FadeSlideIn(
              delay: Duration(milliseconds: 100),
              child: _Benefit(
                icon: Icons.videocam,
                color: AppColors.aqua,
                title: 'Videos sin marca de agua',
                text: 'Elegís si tus videos llevan el sello de StarsVoice o salen limpios.',
              ),
            ),
            const FadeSlideIn(
              delay: Duration(milliseconds: 140),
              child: _Benefit(
                icon: Icons.record_voice_over,
                color: AppColors.violet,
                title: 'Coach personal',
                text:
                    'Lee tu tipo de voz, tu rango y tus resultados y te dice qué técnicas trabajar, qué ejercicios '
                    'hacer y qué canciones te convienen sumar.',
              ),
            ),
            const FadeSlideIn(
              delay: Duration(milliseconds: 180),
              child: _Benefit(
                icon: Icons.folder_shared,
                color: AppColors.amber,
                title: 'Carpeta de alumnos y amigos',
                text:
                    'Si das clases de canto (o querés comparar con tus amigos), guardás la voz y el rango de cada uno '
                    'y ves en cada prueba si mejoraron.',
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (pro) ...[
              GradientButton(
                label: t('ABRIR MI COACH'),
                icon: Icons.record_voice_over,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CoachScreen(authService: widget.authService, repositories: widget.repositories),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => StudentsScreen(authService: widget.authService, repositories: widget.repositories),
                  ),
                ),
                icon: const Icon(Icons.folder_shared, size: 18),
                label: Text(t('MIS CANTANTES')),
              ),
              const SizedBox(height: AppSpacing.md),
              ValueListenableBuilder<bool>(
                valueListenable: ProStatus.hideWatermark,
                builder: (context, hide, _) => SwitchListTile(
                  value: hide,
                  onChanged: ProStatus.setHideWatermark,
                  title: Text(t('Grabar sin marca de agua')),
                  subtitle: Text(t('Tus videos salen sin el sello de StarsVoice')),
                ),
              ),
            ] else ...[
              GradientButton(label: t('SUSCRIBIRME'), icon: Icons.star, onPressed: _subscribe),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: () async {
                      await ProStatus.restore();
                      _snack(ProStatus.store('Buscando tu suscripción en Google Play…'));
                    },
                    child: Text(t('Restaurar compra')),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              const Wrap(
                alignment: WrapAlignment.center,
                spacing: 16,
                runSpacing: 6,
                children: [
                  _Trust(Icons.lock_outline, 'Pago seguro'),
                  _Trust(Icons.event_repeat, 'Sin permanencia'),
                  _Trust(Icons.bolt, 'Se activa al instante'),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                ProStatus.store(t(
                  'Se cobra por Google Play y se renueva cada mes. Lo cancelás cuando quieras desde Google Play → '
                  'Pagos y suscripciones.',
                )),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  const _Benefit({required this.icon, required this.color, required this.title, required this.text});
  final IconData icon;
  final Color color;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: PremiumCard(
        accent: color,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: color.withValues(alpha: 0.18),
                border: Border.all(color: color.withValues(alpha: 0.5)),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t(title), style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(t(text), style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Trust extends StatelessWidget {
  const _Trust(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: AppColors.aqua),
      const SizedBox(width: 5),
      Text(t(label), style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}
