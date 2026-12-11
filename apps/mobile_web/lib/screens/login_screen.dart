import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/legal_links.dart';

/// Registro e ingreso a StarsVoice: pestañas "Crear cuenta" / "Ingresar",
/// email + contraseña, Google y recuperar contraseña.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.authService, required this.repositories});

  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _level = ValueNotifier<double>(0.55);

  bool _register = true;
  bool _hidePassword = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _level.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await action();
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = t('Algo salió mal. Intentá de nuevo.'));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    await _run(
      () => _register
          ? widget.authService.signUpWithEmail(name: _name.text, email: _email.text, password: _password.text)
          : widget.authService.signInWithEmail(_email.text, _password.text),
    );
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = t('Escribí tu email arriba y volvé a tocar "Olvidé mi contraseña".'));
      return;
    }
    await _run(() async {
      await widget.authService.sendPasswordReset(email);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(t('Te mandamos un mail a {email} para cambiar la contraseña.', {'email': email}))));
      }
    });
  }

  InputDecoration _field(String label, IconData icon, {Widget? suffix}) => InputDecoration(
    labelText: t(label),
    prefixIcon: Icon(icon, size: 20, color: AppColors.textSecondary),
    suffixIcon: suffix,
    filled: true,
    fillColor: Colors.white.withValues(alpha: 0.05),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      borderSide: const BorderSide(color: AppColors.violet, width: 1.6),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: Stack(
        children: [
          const AmbientOrb(color: AppColors.violet, top: -140, left: -80, size: 420, opacity: 0.34),
          const AmbientOrb(
            color: AppColors.pink,
            opacity: 0.18,
            bottom: 60,
            right: -140,
            size: 360,
            period: Duration(seconds: 22),
            delay: Duration(seconds: 3),
          ),
          const AmbientOrb(
            color: AppColors.aqua,
            opacity: 0.12,
            top: 380,
            left: -120,
            size: 280,
            period: Duration(seconds: 16),
            delay: Duration(seconds: 5),
          ),
          const Positioned.fill(child: NoiseOverlay()),
          const Positioned.fill(child: AmbientParticles()),
          const AuroraBeam(top: -120),
          const Positioned(left: 0, right: 0, top: 70, child: LivingStaff(height: 150, opacity: 0.5, amplitude: 1.2)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const FadeSlideIn(
                      offset: 0,
                      child: AuroraIconCore(
                        size: 70,
                        outerSize: 150,
                        child: Icon(Icons.mic, size: 32, color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 80),
                      child: Text('StarsVoice', style: AppTypography.wordmark),
                    ),
                    const SizedBox(height: 4),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 120),
                      child: Text(
                        _register ? t('Creá tu cuenta y descubrí tu voz.') : t('Qué bueno verte de nuevo.'),
                        style: AppTypography.serifItalic(size: 20),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 160),
                      child: VoiceWaveform(level: _level, height: 24, barCount: 22, active: true),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 200),
                      child: PremiumCard(
                        elevated: true,
                        halo: true,
                        accent: AppColors.violet,
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _Tabs(
                                register: _register,
                                onChanged: (r) => setState(() {
                                  _register = r;
                                  _error = null;
                                }),
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              AnimatedSize(
                                duration: AppMotion.fast,
                                curve: Curves.easeOut,
                                child: _register
                                    ? Padding(
                                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                                        child: TextFormField(
                                          controller: _name,
                                          textCapitalization: TextCapitalization.words,
                                          textInputAction: TextInputAction.next,
                                          decoration: _field('Tu nombre', Icons.person_outline),
                                          validator: (v) => (v ?? '').trim().length < 2 ? t('Escribí tu nombre.') : null,
                                        ),
                                      )
                                    : const SizedBox(width: double.infinity),
                              ),
                              TextFormField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.email],
                                textInputAction: TextInputAction.next,
                                decoration: _field('Email', Icons.mail_outline),
                                validator: (v) {
                                  final value = (v ?? '').trim();
                                  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)
                                      ? null
                                      : t('Ese email no es válido.');
                                },
                              ),
                              const SizedBox(height: AppSpacing.md),
                              TextFormField(
                                controller: _password,
                                obscureText: _hidePassword,
                                autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _submit(),
                                decoration: _field(
                                  _register ? 'Contraseña (mín. 6 caracteres)' : 'Contraseña',
                                  Icons.lock_outline,
                                  suffix: IconButton(
                                    icon: Icon(
                                      _hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                      size: 20,
                                    ),
                                    onPressed: () => setState(() => _hidePassword = !_hidePassword),
                                  ),
                                ),
                                validator: (v) => (v ?? '').length < 6 ? t('Mínimo 6 caracteres.') : null,
                              ),
                              if (!_register)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: _loading ? null : _forgot,
                                    child: Text(t('Olvidé mi contraseña')),
                                  ),
                                )
                              else
                                const SizedBox(height: AppSpacing.md),
                              AnimatedSize(
                                duration: AppMotion.fast,
                                child: _error == null
                                    ? const SizedBox(width: double.infinity)
                                    : Padding(
                                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                                        child: Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(14),
                                            color: AppColors.error.withValues(alpha: 0.12),
                                            border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
                                          ),
                                          child: Text(
                                            _error!,
                                            style: text.bodySmall?.copyWith(color: const Color(0xFFFFB4BB)),
                                          ),
                                        ),
                                      ),
                              ),
                              GradientButton(
                                label: _loading ? t('UN MOMENTO…') : (_register ? t('CREAR MI CUENTA') : t('INGRESAR')),
                                icon: _register ? Icons.star : Icons.login,
                                onPressed: _loading ? null : _submit,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Row(
                                children: [
                                  Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.12))),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    child: Text(t('o'), style: text.bodySmall),
                                  ),
                                  Expanded(child: Divider(color: Colors.white.withValues(alpha: 0.12))),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) ...[
                                FilledButton.icon(
                                  onPressed: _loading ? null : () => _run(widget.authService.signInWithApple),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.black,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size.fromHeight(48),
                                    shape: const StadiumBorder(),
                                  ),
                                  icon: const Icon(Icons.apple),
                                  label: Text(t('Continuar con Apple')),
                                ),
                                const SizedBox(height: AppSpacing.md),
                              ],
                              OutlinedButton.icon(
                                onPressed: _loading ? null : () => _run(widget.authService.signInWithGoogle),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: const Color(0xFF1F1F1F),
                                  disabledBackgroundColor: Colors.white70,
                                  side: const BorderSide(color: Color(0xFF747775)),
                                  minimumSize: const Size.fromHeight(48),
                                  shape: const StadiumBorder(),
                                  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, letterSpacing: 0.2),
                                ),
                                icon: const _GoogleG(),
                                label: Text(t('Continuar con Google')),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 260),
                      child: Column(
                        children: [
                          Text(
                            t('Al continuar aceptás los términos y la política de privacidad de StarsVoice.'),
                            textAlign: TextAlign.center,
                            style: text.bodySmall,
                          ),
                          TextButton(
                            onPressed: () => openLink(privacyPolicyUrl),
                            child: Text(t('Ver política de privacidad')),
                          ),
                        ],
                      ),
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

/// Selector "Crear cuenta | Ingresar" con la pastilla que se desliza.
class _Tabs extends StatelessWidget {
  const _Tabs({required this.register, required this.onChanged});
  final bool register;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, bool value) => Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(value),
        child: SizedBox(
          height: 42,
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: AppMotion.fast,
              style: AppTypography.mono(
                size: 11,
                letterSpacing: 1.6,
                color: register == value ? const Color(0xFF06101A) : AppColors.textSecondary,
              ),
              child: Text(t(label)),
            ),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        color: Colors.white.withValues(alpha: 0.06),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: AppMotion.fast,
            curve: Curves.easeOut,
            alignment: register ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              child: Container(
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  gradient: AppColors.gradientPrimary,
                ),
              ),
            ),
          ),
          Row(children: [tab('CREAR CUENTA', true), tab('INGRESAR', false)]),
        ],
      ),
    );
  }
}

/// La "G" de Google en sus cuatro colores, dibujada (sin imagenes extra).
class _GoogleG extends StatelessWidget {
  const _GoogleG();

  @override
  Widget build(BuildContext context) => const SizedBox(width: 20, height: 20, child: CustomPaint(painter: _GoogleGPainter()));
}

class _GoogleGPainter extends CustomPainter {
  const _GoogleGPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width * 0.4;
    final rect = Rect.fromCircle(center: c, radius: r);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.19;
    double rad(double deg) => deg * 3.1415926535 / 180;
    canvas.drawArc(rect, rad(220), rad(95), false, ring..color = const Color(0xFFEA4335));
    canvas.drawArc(rect, rad(135), rad(85), false, ring..color = const Color(0xFFFBBC05));
    canvas.drawArc(rect, rad(45), rad(90), false, ring..color = const Color(0xFF34A853));
    canvas.drawArc(rect, rad(0), rad(45), false, ring..color = const Color(0xFF4285F4));
    canvas.drawRect(
      Rect.fromLTRB(c.dx, c.dy - size.width * 0.095, c.dx + r + size.width * 0.095, c.dy + size.width * 0.095),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
