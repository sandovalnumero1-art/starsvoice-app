import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/legal_links.dart';
import '../services/pro_status.dart';
import 'coach_screen.dart';

/// Pantalla de pago de StarsVoice Pro: resumen del pedido (plan, precio,
/// cuenta), medio de pago (Google Play) y confirmacion. Cuando Google Play
/// confirma la suscripcion, la pantalla pasa sola al "¡Listo!".
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key, required this.authService, required this.repositories, this.price = 'USD 1,80'});

  final AuthService authService;
  final AppRepositories repositories;
  final String price;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> with SingleTickerProviderStateMixin {
  late final _celebrate = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  bool _paying = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ProStatus.active.addListener(_onPro);
  }

  @override
  void dispose() {
    ProStatus.active.removeListener(_onPro);
    _celebrate.dispose();
    super.dispose();
  }

  void _onPro() {
    if (!mounted) return;
    setState(() => _paying = false);
    if (ProStatus.isPro) _celebrate.forward(from: 0);
  }

  Future<void> _pay() async {
    setState(() {
      _paying = true;
      _error = null;
    });
    final error = await ProStatus.subscribe();
    if (!mounted) return;
    // Si abrio la compra de Google Play, se espera su confirmacion.
    if (error != null) {
      setState(() {
        _paying = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final email = widget.authService.currentUser?.email ?? '';
    return AuroraScaffold(
      title: t('Confirmar pedido'),
      eyebrow: t('Pago seguro'),
      accent: AppColors.amber,
      body: ValueListenableBuilder<bool>(
        valueListenable: ProStatus.active,
        builder: (context, pro, _) {
          if (pro) {
            return _Done(controller: _celebrate, authService: widget.authService, repositories: widget.repositories);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            children: [
              FadeSlideIn(
                child: PremiumCard(
                  elevated: true,
                  halo: true,
                  accent: AppColors.amber,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient: AppColors.gradientWarm,
                            ),
                            child: const Icon(Icons.star, color: Color(0xFF1A0712)),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('StarsVoice Pro', style: text.titleLarge),
                                Text(t('Suscripción mensual'), style: text.bodySmall),
                              ],
                            ),
                          ),
                          Text(widget.price, style: AppTypography.statNumber(size: 24, color: Colors.white)),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const Divider(),
                      const SizedBox(height: AppSpacing.sm),
                      const _Line(Icons.block, 'Sin publicidad'),
                      const _Line(Icons.videocam, 'Videos sin marca de agua'),
                      const _Line(Icons.record_voice_over, 'Coach personal con técnicas y canciones'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FadeSlideIn(
                delay: const Duration(milliseconds: 80),
                child: PremiumCard(
                  accent: AppColors.blue,
                  child: Column(
                    children: [
                      _Row('Cuenta', email.isEmpty ? t('Invitado') : email),
                      _Row('Medio de pago', ProStatus.store('Google Play')),
                      _Row('Renovación', t('Cada mes, hasta que canceles')),
                      const Divider(),
                      _Row('Total hoy', widget.price, bold: true),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: AppColors.warning.withValues(alpha: 0.12),
                      border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
                    ),
                    child: Text(_error!, style: text.bodySmall),
                  ),
                ),
              FadeSlideIn(
                delay: const Duration(milliseconds: 140),
                child: GradientButton(
                  label: _paying ? ProStatus.store(t('ESPERANDO A GOOGLE PLAY…')) : t('PAGAR {price} / MES', {'price': widget.price}),
                  icon: Icons.lock,
                  onPressed: _paying ? null : _pay,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Center(
                child: TextButton(onPressed: ProStatus.restore, child: Text(t('Ya pagué: restaurar compra'))),
              ),
              Text(
                ProStatus.store(t(
                  'El cobro lo hace Google Play y se renueva solo cada mes. Podés cancelar cuando quieras en Google Play '
                  '→ Pagos y suscripciones. No guardamos los datos de tu tarjeta.',
                )),
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  TextButton(onPressed: () => openLink(termsUrl), child: Text(t('Términos del servicio'))),
                  TextButton(onPressed: () => openLink(privacyPolicyUrl), child: Text(t('Política de privacidad'))),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Icon(icon, size: 18, color: AppColors.amber),
        const SizedBox(width: 10),
        Expanded(child: Text(t(label), style: Theme.of(context).textTheme.bodyMedium)),
        const Icon(Icons.check, size: 16, color: AppColors.aqua),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t(label), style: text.bodySmall),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: (bold ? text.titleMedium : text.bodyMedium)?.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

/// Confirmacion con estrellas que salen disparadas.
class _Done extends StatelessWidget {
  const _Done({required this.controller, required this.authService, required this.repositories});
  final AnimationController controller;
  final AuthService authService;
  final AppRepositories repositories;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                final k = Curves.elasticOut.transform(controller.value.clamp(0.0, 1.0));
                return Transform.scale(
                  scale: 0.4 + 0.6 * k,
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.gradientWarm),
                    child: const Icon(Icons.check_rounded, size: 64, color: Color(0xFF1A0712)),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            GradientTitle(t('¡Ya sos Pro!'), accent: AppColors.amber, style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(
              t('Sin publicidad, videos sin marca de agua y tu coach personal ya están activos.'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.xl),
            GradientButton(
              label: t('ABRIR MI COACH'),
              icon: Icons.record_voice_over,
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => CoachScreen(authService: authService, repositories: repositories),
                ),
              ),
            ),
            TextButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(t('Cerrar'))),
          ],
        ),
      ),
    );
  }
}
