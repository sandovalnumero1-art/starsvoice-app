import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

/// Respuestas de las preguntas iniciales (se guardan en profiles/{uid}.singer).
class SingerInfo {
  const SingerInfo({required this.gender, required this.age, required this.experience});
  final String gender;
  final int age;
  final String experience;
}

const _genders = [
  ('female', 'Mujer', Icons.female),
  ('male', 'Hombre', Icons.male),
  ('other', 'Prefiero no decirlo', Icons.person_outline),
];

const _experiences = [
  ('none', 'Recién empiezo'),
  ('under1', 'Menos de 1 año'),
  ('1to3', '1 a 3 años'),
  ('3to5', '3 a 5 años'),
  ('over5', 'Más de 5 años'),
];

/// Tres preguntas despues del registro: sexo, edad y cuanto tiempo canta.
class SingerInfoScreen extends StatefulWidget {
  const SingerInfoScreen({super.key, required this.onFinished});

  final Future<void> Function(SingerInfo info) onFinished;

  @override
  State<SingerInfoScreen> createState() => _SingerInfoScreenState();
}

class _SingerInfoScreenState extends State<SingerInfoScreen> {
  int _step = 0;
  String? _gender;
  double _age = 25;
  String? _experience;
  bool _saving = false;

  bool get _canContinue => _step == 0 ? _gender != null : _step == 1 ? true : _experience != null;

  Future<void> _next() async {
    if (_step < 2) {
      setState(() => _step++);
      return;
    }
    setState(() => _saving = true);
    await widget.onFinished(SingerInfo(gender: _gender!, age: _age.round(), experience: _experience!));
  }

  Widget _option({required String label, required bool selected, required VoidCallback onTap, IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: PremiumCard(
        onTap: onTap,
        elevated: selected,
        accent: selected ? AppColors.aqua : AppColors.violet,
        child: Row(
          children: [
            if (icon != null) ...[Icon(icon, color: selected ? AppColors.aqua : Colors.white70), const SizedBox(width: 14)],
            Expanded(child: Text(t(label), style: Theme.of(context).textTheme.titleMedium)),
            Icon(selected ? Icons.check_circle : Icons.circle_outlined, color: selected ? AppColors.aqua : AppColors.outline),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final text = Theme.of(context).textTheme;
    switch (_step) {
      case 0:
        return Column(
          key: const ValueKey(0),
          children: [
            for (final g in _genders)
              _option(label: g.$2, icon: g.$3, selected: _gender == g.$1, onTap: () => setState(() => _gender = g.$1)),
          ],
        );
      case 1:
        return Column(
          key: const ValueKey(1),
          children: [
            const SizedBox(height: AppSpacing.xl),
            ShaderMask(
              shaderCallback: (r) => AppColors.gradientPrimary.createShader(r),
              child: Text('${_age.round()}', style: text.displayLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
            ),
            Text(t('años'), style: text.titleMedium),
            const SizedBox(height: AppSpacing.xl),
            Slider(
              value: _age,
              min: 8,
              max: 80,
              divisions: 72,
              activeColor: AppColors.aqua,
              onChanged: (v) => setState(() => _age = v),
            ),
          ],
        );
      default:
        return Column(
          key: const ValueKey(2),
          children: [
            for (final e in _experiences)
              _option(label: e.$2, selected: _experience == e.$1, onTap: () => setState(() => _experience = e.$1)),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['¿Sos hombre o mujer?', '¿Cuántos años tenés?', '¿Cuánto tiempo llevás cantando?'];
    const subtitles = [
      'Lo usamos para ajustar el análisis de tu voz.',
      'La voz cambia con la edad, así te medimos mejor.',
      'Así adaptamos los ejercicios a tu nivel.',
    ];
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: Stack(
        children: [
          AmbientOrb(key: ValueKey(_step), color: AppColors.violet, top: -180, left: -100, size: 400, opacity: 0.28),
          const Positioned.fill(child: NoiseOverlay()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (_step > 0)
                        IconButton(onPressed: () => setState(() => _step--), icon: const Icon(Icons.arrow_back))
                      else
                        const SizedBox(height: 48),
                      const Spacer(),
                      Text('${_step + 1}/3', style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: (_step + 1) / 3),
                      duration: AppMotion.normal,
                      curve: AppMotion.curve,
                      builder: (context, v, _) => LinearProgressIndicator(
                        value: v,
                        minHeight: 6,
                        color: AppColors.aqua,
                        backgroundColor: AppColors.outline,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  Text(t(titles[_step]), style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: AppSpacing.sm),
                  Text(t(subtitles[_step]), style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: AppSpacing.xl),
                  Expanded(
                    child: SingleChildScrollView(
                      child: AnimatedSwitcher(duration: AppMotion.normal, child: _body(context)),
                    ),
                  ),
                  GradientButton(
                    label: t(_step == 2 ? 'LISTO' : 'SIGUIENTE'),
                    onPressed: _canContinue && !_saving ? _next : null,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
