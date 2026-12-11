import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import 'pitch_monitor_screen.dart';
import 'speech_analysis_screen.dart';

/// Pantalla de chequeo de microfono: pide permiso y explica que hacer
/// si esta bloqueado. Una vez concedido, da paso al analisis de voz o a un
/// afinador libre para probar el microfono.
class MicCheckScreen extends StatefulWidget {
  const MicCheckScreen({super.key, required this.permission, required this.authService, required this.repositories});

  final MicrophonePermission permission;
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<MicCheckScreen> createState() => _MicCheckScreenState();
}

class _MicCheckScreenState extends State<MicCheckScreen> {
  MicPermissionState? _state;
  bool _requesting = false;

  @override
  void initState() {
    super.initState();
    widget.permission.check().then((s) {
      if (mounted) setState(() => _state = s);
    });
  }

  Future<void> _request() async {
    setState(() => _requesting = true);
    final result = await widget.permission.request();
    if (!mounted) return;
    setState(() {
      _state = result;
      _requesting = false;
    });
  }

  Future<void> _openSettings() async {
    await widget.permission.openAppSettings();
    final s = await widget.permission.check();
    if (mounted) setState(() => _state = s);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final state = _state;
    final granted = state == MicPermissionState.granted;
    final blocked = state == MicPermissionState.permanentlyDenied;
    final restricted = state == MicPermissionState.restricted;
    return AuroraScaffold(
      title: t('Micrófono'),
      accent: granted ? AppColors.aqua : AppColors.violet,
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: AppSpacing.lg),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - AppSpacing.lg * 2),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FadeSlideIn(child: _MicOrb(active: granted)),
                  const SizedBox(height: AppSpacing.lg),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 60),
                    child: _StatusChip(
                      label: state == null
                          ? t('COMPROBANDO…')
                          : granted
                          ? t('MICRÓFONO LISTO')
                          : (blocked || restricted ? t('MICRÓFONO BLOQUEADO') : t('FALTA EL PERMISO')),
                      color: granted ? AppColors.aqua : (state == null ? AppColors.textTertiary : AppColors.warning),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 100),
                    child: Text(
                      granted ? t('Todo listo para escucharte') : t('Necesitamos escucharte'),
                      textAlign: TextAlign.center,
                      style: AppTypography.serifItalic(size: 32, color: AppColors.textPrimary),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 140),
                    child: Text(
                      _messageFor(state),
                      textAlign: TextAlign.center,
                      style: text.bodyLarge?.copyWith(color: AppColors.textSecondary, height: 1.45),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  if (_requesting) const CircularProgressIndicator(),
                  if (!_requesting && state != null && !granted && !restricted)
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 180),
                      child: GradientButton(
                        label: blocked ? t('ABRIR CONFIGURACIÓN') : t('PERMITIR MICRÓFONO'),
                        icon: blocked ? Icons.tune : Icons.mic,
                        onPressed: blocked ? _openSettings : _request,
                      ),
                    ),
                  if (!_requesting && granted) ...[
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 180),
                      child: GradientButton(
                        label: t('COMENZAR ANÁLISIS DE VOZ'),
                        icon: Icons.record_voice_over,
                        onPressed: () => Navigator.of(context).push(
                          PageRouteBuilder<void>(
                            transitionDuration: const Duration(milliseconds: 520),
                            reverseTransitionDuration: const Duration(milliseconds: 360),
                            pageBuilder: (_, _, _) =>
                                SpeechAnalysisScreen(authService: widget.authService, repositories: widget.repositories),
                            transitionsBuilder: (_, anim, _, child) {
                              final a = CurvedAnimation(parent: anim, curve: AppMotion.expoOut);
                              return FadeTransition(
                                opacity: a,
                                child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(a), child: child),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 220),
                      child: SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.textPrimary,
                            backgroundColor: AppColors.card.withValues(alpha: 0.45),
                            side: BorderSide(color: AppColors.aqua.withValues(alpha: 0.45)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                          ),
                          onPressed: () =>
                              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PitchMonitorScreen())),
                          icon: const Icon(Icons.graphic_eq, color: AppColors.aqua),
                          label: Text(t('Probar afinación en vivo')),
                        ),
                      ),
                    ),
                  ],
                  if (granted) ...[
                    const SizedBox(height: AppSpacing.xl),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 260),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _Hint(emoji: '📱', label: t('A 20–30 cm')),
                          _Hint(emoji: '🤫', label: t('Sin ruido')),
                          _Hint(emoji: '😌', label: t('Voz relajada')),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _messageFor(MicPermissionState? state) {
    switch (state) {
      case null:
        return t('Comprobando el permiso del micrófono…');
      case MicPermissionState.granted:
        return t('Micrófono habilitado. Ya podés analizar tu voz y usar los ejercicios.');
      case MicPermissionState.permanentlyDenied:
        return t('El micrófono está bloqueado. Abrí la configuración, entrá en Permisos y activá el Micrófono.');
      case MicPermissionState.restricted:
        return t('El micrófono está restringido en este dispositivo (control parental u otra política).');
      case MicPermissionState.denied:
      case MicPermissionState.unknown:
        return t('Para medir tu voz, tu afinación y tu rango, la app necesita usar el micrófono.');
    }
  }
}

/// Microfono dibujado (no depende de la fuente de iconos): entra con un
/// rebote, respira, un anillo de luz gira alrededor y salen ondas suaves.
/// Al habilitarse el microfono lanza una onda de festejo.
class _MicOrb extends StatefulWidget {
  const _MicOrb({required this.active});
  final bool active;

  @override
  State<_MicOrb> createState() => _MicOrbState();
}

class _MicOrbState extends State<_MicOrb> with TickerProviderStateMixin {
  late final _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))..repeat();
  late final _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();

  @override
  void didUpdateWidget(covariant _MicOrb old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _enter.forward(from: 0);
  }

  @override
  void dispose() {
    _loop.dispose();
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox(
      width: 240,
      height: 240,
      child: AnimatedBuilder(
        animation: Listenable.merge([_loop, _enter]),
        builder: (context, _) => CustomPaint(
          painter: _OrbPainter(t: _loop.value, enter: _enter.value, active: widget.active),
        ),
      ),
    ),
  );
}

class _OrbPainter extends CustomPainter {
  _OrbPainter({required this.t, required this.enter, required this.active});
  final double t;
  final double enter;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final maxR = size.width / 2;
    final pop = Curves.easeOutBack.transform(enter.clamp(0.0, 1.0));
    final breathe = active ? 1 + 0.035 * math.sin(2 * math.pi * t * 3) : 1.0;
    final coreR = 54.0 * (0.55 + 0.45 * pop) * breathe;
    final fade = Curves.easeOut.transform(enter.clamp(0.0, 1.0));

    // Halo.
    canvas.drawCircle(
      c,
      maxR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            (active ? AppColors.aqua : AppColors.violet).withValues(alpha: (active ? 0.26 : 0.10) * fade),
            AppColors.violet.withValues(alpha: 0.06 * fade),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: c, radius: maxR)),
    );

    if (active) {
      // Ondas que salen y se desvanecen.
      for (var i = 0; i < 3; i++) {
        final p = (t * 2 + i / 3) % 1;
        final r = coreR + (maxR - 4 - coreR) * Curves.easeOut.transform(p);
        final col = Color.lerp(AppColors.violet, AppColors.aqua, p)!;
        canvas.drawCircle(c, r, Paint()..color = col.withValues(alpha: 0.07 * (1 - p) * fade));
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = col.withValues(alpha: 0.6 * (1 - p) * fade),
        );
      }
      // Onda de festejo al entrar / habilitarse.
      if (enter < 1) {
        final r = coreR + (maxR * 1.05 - coreR) * Curves.easeOutCubic.transform(enter);
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 * (1 - enter) + 0.5
            ..color = Colors.white.withValues(alpha: 0.7 * (1 - enter)),
        );
      }
    }

    // Anillo de luz que gira.
    final ringR = coreR + 11;
    final ringRect = Rect.fromCircle(center: c, radius: ringR);
    if (active) {
      final sweep = SweepGradient(
        colors: const [AppColors.violet, AppColors.aqua, AppColors.pink, AppColors.violet],
        transform: GradientRotation(2 * math.pi * t),
      ).createShader(ringRect);
      canvas.drawCircle(
        c,
        ringR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..shader = sweep
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawCircle(
        c,
        ringR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..shader = sweep,
      );
      // Chispas en orbita.
      for (var k = 0; k < 3; k++) {
        final ang = 2 * math.pi * (-t + k / 3);
        final o = c + Offset(math.cos(ang), math.sin(ang)) * (ringR + 14);
        canvas.drawCircle(o, 5, Paint()..color = AppColors.aqua.withValues(alpha: 0.25 * fade)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
        canvas.drawCircle(o, 2.2, Paint()..color = Colors.white.withValues(alpha: 0.9 * fade));
      }
    } else {
      canvas.drawCircle(
        c,
        ringR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = AppColors.outline.withValues(alpha: fade),
      );
    }

    // Sombra y nucleo.
    final core = Rect.fromCircle(center: c, radius: coreR);
    if (active) {
      canvas.drawCircle(
        c + const Offset(0, 10),
        coreR,
        Paint()
          ..color = AppColors.violet.withValues(alpha: 0.55 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
      );
    }
    canvas.drawCircle(
      c,
      coreR,
      Paint()
        ..shader = (active
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF8E6CFF), Color(0xFF4FA8FF), AppColors.aqua],
                  )
                : const LinearGradient(colors: [AppColors.card, AppColors.cardElevated]))
            .createShader(core),
    );
    // Brillo de vidrio arriba a la izquierda.
    canvas.save();
    canvas.clipPath(Path()..addOval(core));
    canvas.drawCircle(
      c + Offset(-coreR * 0.35, -coreR * 0.45),
      coreR * 0.9,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.white.withValues(alpha: active ? 0.38 : 0.08), Colors.transparent],
        ).createShader(Rect.fromCircle(center: c + Offset(-coreR * 0.35, -coreR * 0.45), radius: coreR * 0.9)),
    );
    canvas.restore();
    canvas.drawCircle(
      c,
      coreR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: active ? 0.35 : 0.12),
    );

    _drawMic(canvas, c, coreR / 54 * 1.2 * pop.clamp(0.0, 1.2));
  }

  /// Microfono: capsula con rejilla, soporte en U, pie y base.
  void _drawMic(Canvas canvas, Offset c, double s) {
    final ink = active ? Colors.white : AppColors.textTertiary;
    final capsule = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c + Offset(0, -9 * s), width: 22 * s, height: 34 * s),
      Radius.circular(11 * s),
    );
    if (active) {
      canvas.drawRRect(
        capsule.shift(Offset(0, 2 * s)),
        Paint()
          ..color = const Color(0xFF2A1F7A).withValues(alpha: 0.35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 * s),
      );
    }
    canvas.drawRRect(capsule, Paint()..color = ink);
    final grille = Paint()
      ..color = (active ? const Color(0xFF5B7BFF) : AppColors.card).withValues(alpha: 0.55)
      ..strokeWidth = 1.8 * s
      ..strokeCap = StrokeCap.round;
    for (final y in [-17.0, -11.0, -5.0]) {
      canvas.drawLine(c + Offset(-5 * s, y * s), c + Offset(5 * s, y * s), grille);
    }
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: c + Offset(0, -4 * s), radius: 17 * s), 0.05 * math.pi, 0.9 * math.pi, false, stroke);
    canvas.drawLine(c + Offset(0, 13 * s), c + Offset(0, 22 * s), stroke);
    canvas.drawLine(c + Offset(-9 * s, 22 * s), c + Offset(9 * s, 22 * s), stroke);
    if (!active) {
      canvas.drawLine(
        c + Offset(-20 * s, -24 * s),
        c + Offset(20 * s, 24 * s),
        Paint()
          ..color = AppColors.warning
          ..strokeWidth = 3.2 * s
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OrbPainter o) => o.t != t || o.enter != enter || o.active != active;
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.45)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: [BoxShadow(color: color.withValues(alpha: 0.8), blurRadius: 6)],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(child: Text(label, style: AppTypography.mono(size: 10, color: color, letterSpacing: 2.4))),
      ],
    ),
  );
}

class _Hint extends StatelessWidget {
  const _Hint({required this.emoji, required this.label});
  final String emoji;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 20)),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary),
        ),
      ],
    ),
  );
}
