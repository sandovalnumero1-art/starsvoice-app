import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/coach.dart';
import '../services/exercise_library.dart';
import '../services/local_song_store.dart';
import '../services/progress_repository.dart';
import '../services/voice_profile_store.dart';
import 'exercise_run_screen.dart';
import 'song_detail_screen.dart';

/// Coach personal (Pro): tu diagnostico, las tecnicas que mas te sirven
/// ahora (con ejercicios para practicarlas), canciones de la app en tu tono,
/// canciones para sumar y una rutina semanal.
class CoachScreen extends StatefulWidget {
  const CoachScreen({super.key, required this.authService, required this.repositories});

  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> {
  late final Future<CoachPlan> _plan = _build();

  Future<CoachPlan> _build() async {
    final userId = widget.authService.currentUser?.id ?? '';
    final profile = await VoiceProfileStore.load();
    VocalRangeResult? range;
    ProgressSummary? summary;
    var remote = <Song>[];
    try {
      range = await widget.repositories.vocalRange.fetchLatest(userId);
    } catch (_) {}
    try {
      summary = await widget.repositories.progress.fetchSummary(userId);
    } catch (_) {}
    try {
      remote = await widget.repositories.song.fetchAll();
    } catch (_) {}
    final songs = [...remote, ...LocalSongStore.bundled(), ...await LocalSongStore.imported()];
    return VocalCoach.build(
      family: profile?.family,
      subtype: profile?.subtype,
      tessituraLow: profile?.tessituraLow,
      tessituraHigh: profile?.tessituraHigh,
      rangeLow: range?.lowestNoteMidi,
      rangeHigh: range?.highestNoteMidi,
      accuracy: summary?.avgPitchAccuracy,
      stability: summary?.avgStability,
      streakDays: summary?.streakDays ?? 0,
      practiceMinutes: summary?.practiceMinutes ?? 0,
      sessions: (summary?.exercisesCompleted ?? 0) + (summary?.songsCompleted ?? 0),
      songs: songs,
    );
  }

  void _openExercise(String slug) {
    final exercise = ExerciseLibrary.all().firstWhere((e) => e.slug == slug);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            ExerciseRunScreen(exercise: exercise, authService: widget.authService, repositories: widget.repositories),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AuroraScaffold(
      title: t('Tu coach'),
      eyebrow: 'StarsVoice Pro',
      accent: AppColors.violet,
      body: FutureBuilder<CoachPlan>(
        future: _plan,
        builder: (context, snapshot) {
          final plan = snapshot.data;
          if (plan == null) return const Center(child: CircularProgressIndicator());
          final exercises = {for (final e in ExerciseLibrary.all()) e.slug: ExerciseLibrary.displayTitle(e)};
          var delay = 0;
          Widget appear(Widget child) {
            delay += 50;
            return FadeSlideIn(
              delay: Duration(milliseconds: delay),
              child: child,
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              appear(
                PremiumCard(
                  elevated: true,
                  halo: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(t('TU DIAGNÓSTICO'), style: AppTypography.mono(size: 10, color: AppColors.violet)),
                          const SizedBox(width: 8),
                          const EqualizerBars(bars: 4, height: 10, barWidth: 2.5),
                        ],
                      ),
                      const SizedBox(height: 8),
                      GradientTitle(plan.headline, accent: AppColors.violet, maxLines: 2, style: text.titleLarge),
                      const SizedBox(height: AppSpacing.sm),
                      for (final line in plan.diagnosis)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text('• $line', style: text.bodyMedium),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              appear(_SectionTitle('TÉCNICAS PARA VOS', AppColors.pink)),
              for (final tip in plan.tips)
                appear(
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: PremiumCard(
                      accent: tip.priority >= 3
                          ? AppColors.pink
                          : (tip.priority == 2 ? AppColors.amber : AppColors.aqua),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tip.title, style: text.titleMedium),
                          const SizedBox(height: 4),
                          Text(tip.why, style: text.bodySmall),
                          const SizedBox(height: 8),
                          for (final step in tip.how)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text('→ $step', style: text.bodyMedium),
                            ),
                          if (tip.exerciseSlugs.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final slug in tip.exerciseSlugs)
                                  ActionChip(
                                    avatar: const Icon(Icons.play_arrow, size: 16),
                                    label: Text(exercises[slug] ?? slug),
                                    onPressed: () => _openExercise(slug),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              if (plan.songsInApp.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                appear(_SectionTitle('CANCIONES DE LA APP EN TU TONO', AppColors.aqua)),
                for (final fit in plan.songsInApp)
                  appear(
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: PremiumCard(
                        accent: AppColors.aqua,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => SongDetailScreen(
                              song: fit.song,
                              authService: widget.authService,
                              repositories: widget.repositories,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.music_note, color: AppColors.aqua),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(fit.song.title, style: text.titleMedium),
                                  Text(fit.reason, style: text.bodySmall),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: AppSpacing.sm),
              appear(_SectionTitle('CANCIONES PARA SUMAR', AppColors.amber)),
              appear(
                PremiumCard(
                  accent: AppColors.amber,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final idea in plan.songIdeas)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${idea.title} — ${idea.artist}', style: text.titleSmall),
                              Text(idea.why, style: text.bodySmall),
                            ],
                          ),
                        ),
                      Text(
                        t('Para sumarlas: armá el karaoke (.karl) en ConvertVIDIOS e importalo en Cantar → Agregar canción.'),
                        style: text.bodySmall?.copyWith(color: AppColors.amber),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              appear(_SectionTitle('TU SEMANA', AppColors.blue)),
              appear(
                PremiumCard(
                  accent: AppColors.blue,
                  child: Column(
                    children: [
                      for (final (day, task) in plan.week)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 86,
                                child: Text(day, style: AppTypography.mono(size: 11, color: AppColors.blue)),
                              ),
                              Expanded(child: Text(task, style: text.bodyMedium)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label, this.color);
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Text(t(label), style: AppTypography.mono(size: 10.5, color: color, letterSpacing: 2.4)),
  );
}
