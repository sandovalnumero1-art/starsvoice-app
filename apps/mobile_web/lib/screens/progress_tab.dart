import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/progress_repository.dart';
import '../widgets/training_plan_card.dart';

const _weekdayLabels = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

/// Umbrales de horas acumuladas que definen cada nivel del "camino a
/// 10.000 horas" (la regla de Malcolm Gladwell sobre maestria). El nivel
/// se deriva de minutos practicados reales -- no es XP arbitrario.
const _milestoneHours = [0, 10, 50, 150, 400, 1000, 2000, 3500, 6000, 10000];

int _levelForHours(double hours) {
  var level = 1;
  for (var i = 1; i < _milestoneHours.length; i++) {
    if (hours >= _milestoneHours[i]) level = i + 1;
  }
  return level.clamp(1, _milestoneHours.length);
}

String _formatHours(int h) {
  if (h >= 1000) {
    final thousands = h ~/ 1000;
    final rest = h % 1000;
    return '$thousands.${rest.toString().padLeft(3, '0')}';
  }
  return '$h';
}

class ProgressTab extends StatefulWidget {
  const ProgressTab({super.key, required this.authService, required this.repositories});

  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<ProgressTab> createState() => _ProgressTabState();
}

class _ProgressTabState extends State<ProgressTab> {
  late final Future<ProgressSummary> _future = widget.repositories.progress.fetchSummary(
    widget.authService.currentUser!.id,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const AmbientOrb(color: AppColors.amber, top: -190, right: -140, size: 400, opacity: 0.24),
          const AmbientOrb(
            color: AppColors.blue,
            top: 460,
            left: -180,
            size: 320,
            opacity: 0.18,
            period: Duration(seconds: 22),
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
          const AuroraBeam(top: -340),
          const Positioned(left: 0, right: 0, top: 24, child: LivingStaff(height: 70, opacity: 0.3)),
          SafeArea(
            child: FutureBuilder<ProgressSummary>(
              future: _future,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final summary = snapshot.data!;
                final totalHours = summary.practiceMinutes / 60;
                final level = _levelForHours(totalHours);
                final lower = _milestoneHours[level - 1].toDouble();
                final upper = _milestoneHours[level < _milestoneHours.length ? level : level - 1].toDouble();
                final bracketProgress = level >= _milestoneHours.length
                    ? 1.0
                    : ((totalHours - lower) / (upper - lower)).clamp(0.0, 1.0);
                final overallProgress = (totalHours / _milestoneHours.last).clamp(0.0, 1.0);
                final remainingHours = (upper - totalHours).clamp(0.0, double.infinity);
                final today = DateTime.now();
                final monday = DateTime(today.year, today.month, today.day).subtract(Duration(days: today.weekday - 1));
                final weekDays = List.generate(7, (i) => monday.add(Duration(days: i)));
                final daysThisWeek = weekDays.where(summary.practiceDays.contains).length;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.lg),
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    t('STARSVOICE · CAMINO A 10.000 H'),
                                    style: AppTypography.mono(
                                      size: 10,
                                      letterSpacing: 2,
                                      color: const Color(0xFFFFD29E),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const EqualizerBars(bars: 4, height: 10, barWidth: 2.5),
                                ],
                              ),
                              const SizedBox(height: 4),
                              GradientTitle(
                                t('Progreso'),
                                accent: AppColors.amber,
                                style: Theme.of(context).textTheme.headlineMedium,
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 46,
                          height: 46,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              RingProgress(value: bracketProgress, size: 46, strokeWidth: 3),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(t('NIVEL'), style: AppTypography.mono(size: 6, color: AppColors.textTertiary)),
                                  Text('$level', style: AppTypography.statNumber(size: 16)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FadeSlideIn(child: TrainingPlanCard(authService: widget.authService, repositories: widget.repositories)),
                    const SizedBox(height: AppSpacing.lg),
                    FadeSlideIn(
                      child: PremiumCard(
                        accent: AppColors.amber,
                        elevated: true,
                        sheen: true,
                        halo: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  t('TIEMPO DEDICADO'),
                                  style: AppTypography.mono(size: 10, color: AppColors.textTertiary),
                                ),
                                const Spacer(),
                                VoiceWaveform(level: ValueNotifier<double>(0.5), height: 14, barCount: 6, active: true),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            RichText(
                              text: TextSpan(
                                style: AppTypography.statNumber(size: 40),
                                children: [
                                  TextSpan(text: _formatHours(totalHours.floor())),
                                  TextSpan(
                                    text: 'h ',
                                    style: AppTypography.mono(size: 14, color: AppColors.textTertiary),
                                  ),
                                  TextSpan(text: '${summary.practiceMinutes % 60}'),
                                  TextSpan(
                                    text: t('min'),
                                    style: AppTypography.mono(size: 14, color: AppColors.textTertiary),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(t('Cada sesión se suma · meta 10.000 h'), style: Theme.of(context).textTheme.bodySmall),
                            const SizedBox(height: 2),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                level >= _milestoneHours.length
                                    ? t('10.000 h · NIVEL MÁXIMO')
                                    : t('{n} h · SIGUIENTE NIVEL', {'n': _formatHours(upper.round())}),
                                style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            _LevelPath(level: level),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 60),
                      child: PremiumCard(
                        accent: AppColors.pink,
                        sheen: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t('NIVEL ACTUAL · {n} H', {'n': _formatHours(lower.round())}),
                              style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                RichText(
                                  text: TextSpan(
                                    style: Theme.of(context).textTheme.titleLarge,
                                    children: [
                                      TextSpan(text: '${t('Nivel')} '),
                                      TextSpan(text: '$level', style: AppTypography.statNumber(size: 26)),
                                      TextSpan(
                                        text: '/${_milestoneHours.length}',
                                        style: AppTypography.mono(size: 13, color: AppColors.textTertiary),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${(bracketProgress * 100).toStringAsFixed(1).replaceAll('.', ',')}%',
                                  style: AppTypography.statNumber(size: 20),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              child: LinearProgressIndicator(
                                value: bracketProgress,
                                minHeight: 7,
                                backgroundColor: AppColors.bgPrimary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            if (level < _milestoneHours.length)
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    t('{n} h para el Nivel {l}', {'n': _formatHours(remainingHours.round()), 'l': level + 1}),
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                  Text(
                                    '${_formatHours(upper.round())} h',
                                    style: AppTypography.mono(size: 10.5, color: AppColors.textTertiary),
                                  ),
                                ],
                              ),
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  t('{p}% del camino a 10.000 h', {'p': (overallProgress * 100).toStringAsFixed(1).replaceAll('.', ',')}),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              child: LinearProgressIndicator(
                                value: overallProgress,
                                minHeight: 4,
                                backgroundColor: AppColors.bgPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 90),
                      child: PremiumCard(
                        accent: AppColors.aqua,
                        sheen: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.nightlight_round, size: 15, color: AppColors.violet),
                                const SizedBox(width: AppSpacing.xs),
                                Text(
                                  t('Racha de {n} días', {'n': summary.streakDays}),
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.onSurface),
                                ),
                                const Spacer(),
                                Text(
                                  t('ESTA SEMANA {n}/7', {'n': daysThisWeek}),
                                  style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            _WeekCalendar(practiceDays: summary.practiceDays, weekDays: weekDays),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      children: [
                        Expanded(
                          child: _MiniStatCard(
                            delay: 120,
                            value: summary.avgPitchAccuracy.round(),
                            suffix: '%',
                            label: t('Afinación prom.'),
                            ringValue: summary.avgPitchAccuracy / 100,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: _MiniStatCard(
                            delay: 150,
                            value: summary.avgStability.round(),
                            suffix: '%',
                            label: t('Estabilidad'),
                            ringValue: summary.avgStability / 100,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: _MiniStatCard(
                            delay: 180,
                            value: summary.practiceMinutes,
                            suffix: t('min'),
                            label: t('{n} ejercicios', {'n': summary.exercisesCompleted}),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelPath extends StatelessWidget {
  const _LevelPath({required this.level});
  final int level;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < _milestoneHours.length; i++) ...[
            if (i > 0)
              Container(
                width: 18,
                height: 2,
                color: i <= level - 1 ? AppColors.aqua.withValues(alpha: 0.6) : AppColors.outline,
              ),
            Column(
              children: [
                _LevelDot(index: i + 1, current: level),
                const SizedBox(height: 4),
                SizedBox(
                  width: 30,
                  child: Text(
                    i == 0
                        ? '0h'
                        : (_milestoneHours[i] >= 1000 ? _formatHours(_milestoneHours[i]) : '${_milestoneHours[i]}'),
                    textAlign: TextAlign.center,
                    style: AppTypography.mono(size: 7.5, color: AppColors.textTertiary),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _LevelDot extends StatelessWidget {
  const _LevelDot({required this.index, required this.current});
  final int index;
  final int current;

  @override
  Widget build(BuildContext context) {
    final isCurrent = index == current;
    final done = index <= current;
    final size = isCurrent ? 26.0 : 20.0;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: done ? AppColors.gradientPrimary : null,
        color: done ? null : AppColors.cardElevated,
        border: done ? null : Border.all(color: AppColors.outline),
        boxShadow: isCurrent ? [BoxShadow(color: AppColors.violet.withValues(alpha: 0.6), blurRadius: 12)] : null,
      ),
      child: Text(
        '$index',
        style: AppTypography.mono(size: isCurrent ? 11 : 9, color: done ? Colors.white : AppColors.textTertiary),
      ),
    );
  }
}

class _WeekCalendar extends StatelessWidget {
  const _WeekCalendar({required this.practiceDays, required this.weekDays});
  final Set<DateTime> practiceDays;
  final List<DateTime> weekDays;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (var i = 0; i < 7; i++)
          Column(
            children: [
              Text(t(_weekdayLabels[i]), style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: practiceDays.contains(weekDays[i]) ? AppColors.gradientPrimary : null,
                  border: practiceDays.contains(weekDays[i])
                      ? null
                      : Border.all(color: Theme.of(context).colorScheme.outline, width: 1.5),
                ),
                child: practiceDays.contains(weekDays[i])
                    ? const Icon(Icons.check, size: 13, color: Colors.white)
                    : null,
              ),
            ],
          ),
      ],
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  const _MiniStatCard({
    required this.value,
    required this.label,
    required this.delay,
    this.suffix = '',
    this.ringValue,
  });

  final int value;
  final String label;
  final String suffix;
  final int delay;
  final double? ringValue;

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      delay: Duration(milliseconds: delay),
      child: PremiumCard(
        accent: AppColors.amber,
        sheen: true,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: RichText(
                    text: TextSpan(
                      style: AppTypography.statNumber(size: 20),
                      children: [
                        TextSpan(text: '$value'),
                        TextSpan(
                          text: suffix,
                          style: AppTypography.mono(size: 10, color: AppColors.textTertiary),
                        ),
                      ],
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (ringValue != null) RingProgress(value: ringValue!, size: 24, strokeWidth: 3),
              ],
            ),
            const SizedBox(height: 4),
            Text(label, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}
