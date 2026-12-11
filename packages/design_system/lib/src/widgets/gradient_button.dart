import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_colors.dart';
import '../app_motion.dart';
import '../app_spacing.dart';
import '../decor_loop.dart';

/// Boton principal premium: degradado violeta -> azul con un glow que
/// respira y un brillo diagonal que lo recorre cada tanto, ademas del
/// feedback hapatico y la pequena animacion de escala al presionar. Para
/// los llamados a la accion mas importantes (empezar entrenamiento,
/// login, onboarding); el resto de los botones usan
/// FilledButton/OutlinedButton normales, ya temizados por AppTheme.
class GradientButton extends StatefulWidget {
  const GradientButton({super.key, required this.label, required this.onPressed, this.icon});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  State<GradientButton> createState() => _GradientButtonState();
}

const _onAurora = Color(0xFF06101A);

class _GradientButtonState extends State<GradientButton> with SingleTickerProviderStateMixin, DecorLoopHost {
  bool _pressed = false;
  // Rendimiento: la sombra es fija (antes su blur cambiaba en cada cuadro,
  // lo mas caro del boton), el degradado fluye a 24 fps y el brillo pasa
  // cada 3.8s sin pedir cuadros mientras descansa.
  late final _flow = decorLoop(const Duration(seconds: 5), fps: 24);
  late final _shine = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))
    ..addStatusListener(_onShineStatus)
    ..forward();
  Timer? _shineIdle;

  void _onShineStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _shineIdle = Timer(const Duration(milliseconds: 1900), () {
      if (mounted) _shine.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _shineIdle?.cancel();
    _shine.dispose();
    super.dispose();
  }

  void _setPressed(bool value) {
    if (widget.onPressed == null) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null;
    return RepaintBoundary(
      child: GestureDetector(
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onPressed?.call();
        },
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1.0,
          duration: AppMotion.fast,
          curve: AppMotion.curve,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              boxShadow: disabled
                  ? null
                  : [
                      BoxShadow(
                        color: Color.lerp(AppColors.violet, AppColors.blue, 0.5)!.withValues(alpha: 0.55),
                        blurRadius: 32,
                        spreadRadius: -6,
                        offset: const Offset(0, 14),
                      ),
                      BoxShadow(
                        color: Colors.white.withValues(alpha: 0.32),
                        blurRadius: 0,
                        spreadRadius: -1,
                        offset: const Offset(0, -1),
                      ),
                    ],
            ),
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _flow,
                builder: (context, child) {
                  final shift = _flow.value * 4;
                  return Container(
                    height: 56,
                    width: double.infinity,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: disabled
                          ? null
                          : LinearGradient(
                              colors: const [AppColors.violet, AppColors.pink, AppColors.blue, AppColors.aqua],
                              begin: Alignment(-1 - shift, 0),
                              end: Alignment(1 - shift, 0),
                              tileMode: TileMode.mirror,
                            ),
                      color: disabled ? AppColors.card : null,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: child,
                  );
                },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (!disabled)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedBuilder(
                            animation: _shine,
                            builder: (context, _) {
                              return LayoutBuilder(
                                builder: (context, constraints) {
                                  final w = constraints.maxWidth;
                                  final t = _shine.value;
                                  final dx = -w * 0.5 + Curves.easeInOut.transform(t) * w * 1.6;
                                  return Transform.translate(
                                    offset: Offset(dx, 0),
                                    child: Transform.rotate(
                                      angle: -0.35,
                                      child: Container(
                                        width: w * 0.28,
                                        height: constraints.maxHeight * 2,
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              Colors.transparent,
                                              Colors.white.withValues(alpha: 0.32),
                                              Colors.transparent,
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (widget.icon != null) ...[
                            Icon(widget.icon, color: disabled ? AppColors.textTertiary : _onAurora, size: 20),
                            const SizedBox(width: AppSpacing.sm),
                          ],
                          Flexible(
                            child: Text(
                              widget.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: disabled ? AppColors.textTertiary : _onAurora,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
