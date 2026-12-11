import 'dart:math' as math;

import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/pro_status.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/device_microphone_permission.dart';
import '../services/progress_repository.dart';
import '../services/exercise_library.dart';
import '../services/singer_info_store.dart';
import 'exercise_list_screen.dart';
import 'exercise_run_screen.dart';
import 'mic_check_screen.dart';
import 'coach_screen.dart';
import 'pro_screen.dart';
import 'voice_songs_screen.dart';
import '../services/voice_profile_store.dart';

const _voiceTypeLabels = {
  VoiceType.bajo: 'Bajo',
  VoiceType.baritono: 'Barítono',
  VoiceType.tenor: 'Tenor',
  VoiceType.contralto: 'Contralto',
  VoiceType.mezzosoprano: 'Mezzosoprano',
  VoiceType.soprano: 'Soprano',
};

class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.authService, required this.repositories});

  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  late Future<(Profile, VocalRangeResult?, VoiceTypeEstimate?, Entitlement, ProgressSummary, StoredVoiceProfile?)>
  _future = _load();

  Future<(Profile, VocalRangeResult?, VoiceTypeEstimate?, Entitlement, ProgressSummary, StoredVoiceProfile?)>
  _load() async {
    final userId = widget.authService.currentUser!.id;
    // En paralelo: antes cada consulta esperaba a la anterior.
    return (
      widget.repositories.profile.fetchProfile(userId),
      widget.repositories.vocalRange.fetchLatest(userId),
      widget.repositories.voiceType.fetchLatest(userId),
      widget.repositories.profile.fetchEntitlement(userId),
      widget.repositories.progress.fetchSummary(userId),
      VoiceProfileStore.load(),
    ).wait;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const AmbientOrb(color: AppColors.violet, top: -200, right: -150, size: 420, opacity: 0.35),
          const AmbientOrb(
            color: AppColors.blue,
            top: 420,
            left: -170,
            size: 300,
            opacity: 0.2,
            period: Duration(seconds: 20),
            delay: Duration(seconds: 4),
          ),
          const AmbientOrb(
            color: AppColors.pink,
            bottom: 140,
            right: -170,
            size: 300,
            opacity: 0.17,
            period: Duration(seconds: 24),
            delay: Duration(seconds: 6),
          ),
          const Positioned.fill(child: NoiseOverlay()),
          const Positioned.fill(child: AmbientParticles()),
          const AuroraBeam(top: -360),
          const Positioned(left: 0, right: 0, top: 36, child: LivingStaff(height: 96, opacity: 0.42)),
          FutureBuilder<
            (Profile, VocalRangeResult?, VoiceTypeEstimate?, Entitlement, ProgressSummary, StoredVoiceProfile?)
          >(
            future: _future,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final (profile, range, voiceType, entitlement, summary, stored) = snapshot.data!;
              final initial = (profile.fullName?.isNotEmpty ?? false) ? profile.fullName![0].toUpperCase() : '?';
              return SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.lg, AppSpacing.xl, AppSpacing.xl),
                  children: [
                    FadeSlideIn(
                      child: Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(t('Hola, '), style: Theme.of(context).textTheme.headlineMedium),
                                ShimmerText(
                                  profile.fullName ?? t('cantante'),
                                  style: Theme.of(context).textTheme.headlineMedium,
                                ),
                              ],
                            ),
                          ),
                          if (!entitlement.isPro && !ProStatus.isPro) ...[
                            GestureDetector(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      ProScreen(authService: widget.authService, repositories: widget.repositories),
                                ),
                              ),
                              child: const AccentTag(label: 'PRO'),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                          ],
                          _AvatarRing(initial: initial),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    FadeSlideIn(
                      child: Row(
                        children: [
                          Text(t('Entrenemos tu voz hoy.'), style: Theme.of(context).textTheme.bodyLarge),
                          const SizedBox(width: 10),
                          const EqualizerBars(height: 16),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 80),
                      child: PremiumCard(
                        elevated: true,
                        sheen: true,
                        halo: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t('Tu voz'), style: Theme.of(context).textTheme.labelSmall),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    stored != null
                                        ? stored.label
                                        : (voiceType != null ? t(_voiceTypeLabels[voiceType.estimatedType]!) : '--'),
                                    style: Theme.of(context).textTheme.headlineSmall,
                                  ),
                                ),
                                if (stored != null || voiceType != null) ...[
                                  const SizedBox(width: AppSpacing.sm),
                                  AccentTag(
                                    label: stored != null && stored.fromSinging
                                        ? t('{n}% CONFIANZA', {'n': (stored.confidence * 100).round()})
                                        : t('ESTIMADO'),
                                  ),
                                ],
                              ],
                            ),
                            if (stored?.tessituraLow != null && stored?.tessituraHigh != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                t('Tesitura cómoda: {a} – {b}', {'a': midiToNoteName(stored!.tessituraLow!), 'b': midiToNoteName(stored.tessituraHigh!)}),
                                style: AppTypography.mono(size: 10.5, color: AppColors.aqua),
                              ),
                            ],
                            const Divider(height: AppSpacing.xxl),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(t('Rango actual'), style: Theme.of(context).textTheme.labelSmall),
                                    const SizedBox(height: AppSpacing.sm),
                                    Text(
                                      range != null
                                          ? '${midiToNoteName(range.lowestNoteMidi)} — ${midiToNoteName(range.highestNoteMidi)}'
                                          : t('Todavia no medido'),
                                      style: Theme.of(context).textTheme.headlineSmall,
                                    ),
                                  ],
                                ),
                                if (range != null)
                                  Text(t('{n} semitonos', {'n': range.rangeSemitones}), style: AppTypography.mono(size: 11)),
                              ],
                            ),
                            if (range != null) ...[
                              const SizedBox(height: AppSpacing.md),
                              PianoKeyboard(
                                lowestMidi: range.lowestNoteMidi,
                                highestMidi: range.highestNoteMidi,
                                startMidi: (range.lowestNoteMidi ~/ 12) * 12,
                                endMidi: math.max(
                                  (range.lowestNoteMidi ~/ 12) * 12 + 24,
                                  ((range.highestNoteMidi + 12) ~/ 12) * 12,
                                ),
                                height: 64,
                                autoplay: true,
                                showRangeMarkers: false,
                              ),
                            ],
                            // Bien a la vista, debajo del teclado.
                            const SizedBox(height: AppSpacing.lg),
                            GradientButton(
                              label: t('DESCUBRÍ TU VOZ'),
                              icon: Icons.record_voice_over,
                              onPressed: () async {
                                await Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => MicCheckScreen(
                                      permission: DeviceMicrophonePermission(),
                                      authService: widget.authService,
                                      repositories: widget.repositories,
                                    ),
                                  ),
                                );
                                // Al volver de la prueba, mostrar el resultado nuevo.
                                if (mounted) setState(() => _future = _load());
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 110),
                      child: PremiumCard(
                        accent: AppColors.pink,
                        sheen: true,
                        child: Row(
                          children: [
                            SizedBox(
                              width: 68,
                              height: 68,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  RingProgress(value: summary.avgPitchAccuracy / 100, size: 68, strokeWidth: 6),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${summary.avgPitchAccuracy.round()}',
                                        style: AppTypography.statNumber(size: 20),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.only(bottom: 3, left: 1),
                                        child: Text('%', style: AppTypography.mono(size: 10)),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.lg),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(t('AFINACIÓN'), style: AppTypography.mono(size: 10, color: AppColors.textTertiary)),
                                  const SizedBox(height: 6),
                                  MiniSparkline(
                                    values: _sparklineFor(summary.avgPitchAccuracy),
                                    width: double.infinity,
                                    height: 40,
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        summary.avgPitchAccuracy >= 70 ? Icons.trending_up : Icons.trending_flat,
                                        size: 14,
                                        color: AppColors.aqua,
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          t(
                                            summary.avgPitchAccuracy >= 70
                                                ? 'Muy buen progreso esta semana'
                                                : 'Segui practicando para mejorar',
                                          ),
                                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.aqua),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 140),
                      child: _DailyExerciseCard(
                        onOpen: (exercise) => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ExerciseRunScreen(
                              exercise: exercise,
                              authService: widget.authService,
                              repositories: widget.repositories,
                            ),
                          ),
                        ),
                        onSeeAll: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ExerciseListScreen(authService: widget.authService, repositories: widget.repositories),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 180),
                      child: ValueListenableBuilder<bool>(
                        valueListenable: ProStatus.active,
                        builder: (context, pro, _) => PremiumCard(
                          accent: AppColors.amber,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => pro
                                  ? CoachScreen(authService: widget.authService, repositories: widget.repositories)
                                  : ProScreen(authService: widget.authService, repositories: widget.repositories),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.record_voice_over, color: AppColors.amber, size: 30),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t(pro ? 'TU COACH' : 'TU COACH · PRO'),
                                      style: AppTypography.mono(size: 10, color: AppColors.amber, letterSpacing: 2.4),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      ProStatus.store(t(
                                        pro
                                            ? 'Qué técnicas, ejercicios y canciones te convienen hoy'
                                            : 'Un plan a tu medida, sin publicidad y videos sin marca · USD 1,80/mes',
                                      )),
                                      style: Theme.of(context).textTheme.bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right, color: AppColors.amber),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 220),
                      child: PremiumCard(
                        accent: AppColors.pink,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                VoiceSongsScreen(authService: widget.authService, repositories: widget.repositories),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.library_music, color: AppColors.pink, size: 30),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t('TEMAS PARA TU VOZ'),
                                    style: AppTypography.mono(size: 10, color: AppColors.pink, letterSpacing: 2.4),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    t('Canciones que te quedan cómodas y en qué tono empezar'),
                                    style: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, color: AppColors.pink),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

List<double> _sparklineFor(double accuracy) {
  final base = (accuracy / 100).clamp(0.15, 0.95);
  const shape = [0.35, 0.42, 0.3, 0.55, 0.48, 0.68, 0.6, 0.8, 0.72, 0.9];
  return [for (final s in shape) (s * 0.55 + base * 0.45).clamp(0.05, 1.0)];
}

class _AvatarRing extends StatefulWidget {
  const _AvatarRing({required this.initial});
  final String initial;

  @override
  State<_AvatarRing> createState() => _AvatarRingState();
}

class _AvatarRingState extends State<_AvatarRing> with DecorLoopHost {
  late final _spin = decorLoop(const Duration(seconds: 6), fps: 30);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Sombra fija: solo gira el anillo de color.
          DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: AppColors.blue.withValues(alpha: 0.45), blurRadius: 14, spreadRadius: -3)],
            ),
            child: const SizedBox.expand(),
          ),
          AnimatedBuilder(
            animation: _spin,
            builder: (context, _) => Transform.rotate(
              angle: _spin.value * 2 * math.pi,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                    colors: [
                      AppColors.violet,
                      AppColors.blue,
                      AppColors.aqua,
                      AppColors.aqua.withValues(alpha: 0),
                      AppColors.violet,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.all(2.5),
            decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.cardElevated),
            alignment: Alignment.center,
            child: Text(widget.initial, style: AppTypography.statNumber(size: 20)),
          ),
        ],
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 52,
        height: 52,
        child: Stack(
          alignment: Alignment.center,
          children: [
            const _Ripple(delay: Duration.zero),
            const _Ripple(delay: Duration(milliseconds: 900)),
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                gradient: AppColors.gradientPrimary,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(color: AppColors.blue.withValues(alpha: 0.5), blurRadius: 20, offset: const Offset(0, 8)),
                ],
              ),
              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 26),
            ),
          ],
        ),
      ),
    );
  }
}

class _Ripple extends StatefulWidget {
  const _Ripple({required this.delay});
  final Duration delay;

  @override
  State<_Ripple> createState() => _RippleState();
}

class _RippleState extends State<_Ripple> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 2500));

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _controller.repeat();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Opacity(
          opacity: (1 - t) * 0.6,
          child: Transform.scale(
            scale: 1 + t * 0.6,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.blue, width: 1.4),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Ejercicio del dia (cambia cada dia): nombre, forma de la melodia y play.
class _DailyExerciseCard extends StatelessWidget {
  const _DailyExerciseCard({required this.onOpen, required this.onSeeAll});
  final ValueChanged<Exercise> onOpen;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final exercise = ExerciseLibrary.todayPick(ExerciseLibrary.all(), SingerInfoStore.cached?.level)!;
    final notes = (exercise.targetPattern['notes'] as List).cast<int>();
    return PremiumCard(
      accent: AppColors.aqua,
      onTap: () => onOpen(exercise),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      t('EJERCICIO DEL DÍA'),
                      style: AppTypography.mono(size: 10, color: AppColors.aqua, letterSpacing: 2),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: onSeeAll,
                      child: Text(t('Ver todos'), style: AppTypography.mono(size: 10, color: AppColors.textSecondary)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  ExerciseLibrary.displayTitle(exercise),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.serifItalic(size: 22, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 30,
                  child: CustomPaint(painter: _DailyContour(notes), size: Size.infinite),
                ),
                const SizedBox(height: 6),
                Text(
                  t(notes.length == 1 ? '{n} nota · {s} s · ajustado a tu voz' : '{n} notas · {s} s · ajustado a tu voz', {
                    'n': notes.length,
                    's': ExerciseLibrary.estimatedSeconds(exercise),
                  }),
                  style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          _PlayButton(onTap: () => onOpen(exercise)),
        ],
      ),
    );
  }
}

class _DailyContour extends CustomPainter {
  _DailyContour(this.notes);
  final List<int> notes;

  @override
  void paint(Canvas canvas, Size size) {
    if (notes.isEmpty) return;
    final lo = notes.reduce(math.min);
    final hi = notes.reduce(math.max);
    final span = math.max(4, hi - lo);
    Offset at(int i) => Offset(
      notes.length == 1 ? size.width / 2 : 4 + i / (notes.length - 1) * (size.width - 8),
      size.height - 4 - (notes[i] - lo + (span - (hi - lo)) / 2) / span * (size.height - 8),
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < notes.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    final rect = Offset.zero & size;
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [AppColors.violet.withValues(alpha: 0.2), AppColors.aqua.withValues(alpha: 0.2)],
        ).createShader(rect),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(colors: [AppColors.violet, AppColors.blue, AppColors.aqua]).createShader(rect),
    );
    final dot = Paint()..color = Colors.white;
    for (var i = 0; i < notes.length; i++) {
      canvas.drawCircle(at(i), 2.4, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _DailyContour oldDelegate) => oldDelegate.notes != notes;
}
