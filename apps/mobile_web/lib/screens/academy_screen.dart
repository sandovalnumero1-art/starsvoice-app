import 'dart:async';
import 'dart:math' as math;

import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/academy_catalog.dart';
import '../services/academy_log.dart';
import '../services/anatomy_3d.dart';
import '../services/anatomy_lab_data.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/exercise_library.dart';
import '../services/singing_course.dart';
import '../services/piano_player.dart';
import '../services/technique_academy.dart';
import '../services/technique_progress_store.dart';
import '../services/voice_profile_store.dart';
import '../services/voice_synth.dart';
import 'academy_stats_screen.dart';
import 'anatomy_lab_screen.dart';
import 'course_screen.dart';
import 'ear_training_screen.dart';
import 'exercise_run_screen.dart';
import 'guided_practice_screen.dart';
import 'routine_screen.dart';
import 'teacher_screen.dart';
import 'similar_singers_screen.dart';
import '../widgets/tech_glyph.dart';

const _measureLabels = {
  TechMeasure.vibrato: 'Velocidad, amplitud y regularidad del vibrato',
  TechMeasure.dynamics: 'Volumen: rango, forma y si la afinación se mantiene',
  TechMeasure.glide: 'Si deslizás entre las notas sin saltar',
  TechMeasure.breaks: 'Quiebres (saltos bruscos) al cambiar de registro',
  TechMeasure.sustain: 'Cuántos segundos sostenés la nota y su estabilidad',
  TechMeasure.articulation: 'Notas ligadas o cortas y separadas',
  TechMeasure.agility: 'Cuántas notas rápidas quedan definidas',
};

/// Practica ya la tecnica: el ejercicio que toca segun tu nivel (guiado o
/// cantado).
Future<void> practiceNow(
  BuildContext context, {
  required String techId,
  required AuthService authService,
  required AppRepositories repositories,
}) async {
  final (slug, _) = await TechniqueProgressStore.next(techId);
  final found = TechniqueAcademy.lookup(slug);
  if (found == null || !context.mounted) return;
  final Widget screen;
  if (found.$3.guided) {
    screen = GuidedPracticeScreen(tech: found.$1, exercise: found.$3);
  } else {
    final ex = ExerciseLibrary.academyExercise(slug);
    if (ex == null) return;
    screen = ExerciseRunScreen(exercise: ex, authService: authService, repositories: repositories);
  }
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
}

/// Abre una rutina de tecnicas: muestra los ejercicios (cada uno del nivel
/// y la velocidad de tu progreso) y empieza.
Future<void> startTechRoutine(
  BuildContext context, {
  required List<String> techIds,
  required String title,
  required AuthService authService,
  required AppRepositories repositories,
}) async {
  final items = <(Technique, int, Exercise)>[];
  for (final id in techIds) {
    final tech = TechniqueAcademy.byId(id);
    if (tech == null) continue;
    final (slug, _) = await TechniqueProgressStore.next(id);
    final ex = ExerciseLibrary.academyExercise(slug);
    final found = TechniqueAcademy.lookup(slug);
    if (ex != null && found != null) items.add((tech, found.$2, ex));
  }
  if (items.isEmpty || !context.mounted) return;
  final text = Theme.of(context).textTheme;
  final go = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: AppColors.bgSecondary,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t('TU RUTINA'), style: AppTypography.mono(size: 10, color: AppColors.aqua, letterSpacing: 2)),
            const SizedBox(height: 4),
            GradientTitle(title, accent: AppColors.aqua, maxLines: 2, style: text.titleLarge),
            const SizedBox(height: 4),
            Text(
              t('Cada ejercicio va en tu tono, en tu nivel y a tu velocidad.'),
              style: text.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            for (final (tech, lvl, ex) in items)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  children: [
                    TechBadge(tech.id, color: tech.color, size: 34, glow: false),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t(tech.name), style: text.titleSmall),
                          Text(
                            '${ExerciseLibrary.displayTitle(ex)} · ${t(levelNames[lvl])}',
                            style: text.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.sm),
            GradientButton(
              label: t('EMPEZAR RUTINA'),
              icon: Icons.play_arrow_rounded,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    ),
  );
  if (go != true || !context.mounted) return;
  final exercises = [for (final i in items) i.$3];
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ExerciseRunScreen(
        exercise: exercises.first,
        queue: exercises.skip(1).toList(),
        authService: authService,
        repositories: repositories,
      ),
    ),
  );
}

/// Academia vocal: 20 tecnicas con ejercicios reales que se adaptan a tu
/// voz y a tu progreso, cantantes parecidos y rutinas combinadas.
class AcademyScreen extends StatefulWidget {
  const AcademyScreen({super.key, required this.authService, required this.repositories});
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<AcademyScreen> createState() => _AcademyScreenState();
}

class _AcademyScreenState extends State<AcademyScreen> {
  Map<String, TechProgress> _progress = {};
  List<String> _next = const [];
  Technique? _continue;
  Set<String> _course = {};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final p = await TechniqueProgressStore.load();
    final n = await TechniqueProgressStore.suggestedTechniques();
    final log = await AcademyLog.load();
    final course = await CourseProgress.load();
    Technique? last;
    for (final e in log.reversed) {
      last = TechniqueAcademy.byId(e.tech);
      if (last != null) break;
    }
    if (!mounted) return;
    setState(() {
      _progress = Map.of(p);
      _next = n;
      _continue = last;
      _course = Set.of(course);
    });
  }

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    unawaited(_refresh());
  }

  void _openCategory(AcademyCategory c) => _push(switch (c.tool) {
    AcademyTool.earTraining => const EarTrainingScreen(),
    AcademyTool.routines => RoutineScreen(authService: widget.authService, repositories: widget.repositories),
    AcademyTool.teacher => TeacherScreen(authService: widget.authService, repositories: widget.repositories),
    AcademyTool.progress => const AcademyStatsScreen(),
    null => c.techIds.length == 1 && TechniqueAcademy.byId(c.techIds.first) != null
        ? TechniqueScreen(tech: TechniqueAcademy.byId(c.techIds.first)!, authService: widget.authService, repositories: widget.repositories)
        : AcademyCategoryScreen(cat: c, authService: widget.authService, repositories: widget.repositories),
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AuroraScaffold(
      title: t('Academia vocal'),
      eyebrow: t('Técnica'),
      accent: AppColors.violet,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
        children: [
          Text(
            t('{c} categorías y {n} técnicas con ejercicios reales: escuchás la guía, cantás y la app mide tu voz. Todo se ajusta a tu tesitura y a tu progreso.', {
              'c': academyCategories.length,
              'n': TechniqueAcademy.techniques.length,
            }),
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          _CourseCard(
            done: _course,
            onTap: () => _push(CourseScreen(authService: widget.authService, repositories: widget.repositories)),
          ),
          const SizedBox(height: AppSpacing.md),
          if (_continue case final c?) ...[
            PremiumCard(
              accent: c.color,
              onTap: () => _push(TechniqueScreen(tech: c, authService: widget.authService, repositories: widget.repositories)),
              child: Row(
                children: [
                  TechBadge(c.id, color: c.color, size: 40),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t('CONTINUAR APRENDIENDO'), style: AppTypography.mono(size: 10, color: c.color, letterSpacing: 2.4)),
                        const SizedBox(height: 2),
                        Text(t(c.name), style: text.titleSmall),
                        if (_progress[c.id] case final p?)
                          Text(t('{nivel} · último {n}%', {'nivel': t(levelNames[p.level]), 'n': p.last ?? 0}), style: text.bodySmall),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (_next.isNotEmpty)
            PremiumCard(
              accent: AppColors.aqua,
              sheen: true,
              onTap: () async {
                await startTechRoutine(
                  context,
                  techIds: _next,
                  title: t('Tu próxima sesión'),
                  authService: widget.authService,
                  repositories: widget.repositories,
                );
                unawaited(_refresh());
              },
              child: Row(
                children: [
                  const Icon(Icons.insights, color: AppColors.aqua, size: 30),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t('TU PRÓXIMA SESIÓN'), style: AppTypography.mono(size: 10, color: AppColors.aqua, letterSpacing: 2.4)),
                        const SizedBox(height: 4),
                        Text(
                          _next.map((id) => t(TechniqueAcademy.byId(id)!.name)).join(' → '),
                          style: text.titleSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(t('Se adapta a lo que más te cuesta'), style: text.bodySmall),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _GlyphTile(
                  glyph: 'fraseo',
                  color: AppColors.violet,
                  title: t('Profesor vocal'),
                  subtitle: t('Preguntale lo que quieras'),
                  onTap: () => _push(TeacherScreen(authService: widget.authService, repositories: widget.repositories)),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _GlyphTile(
                  glyph: 'rutina',
                  color: AppColors.amber,
                  title: t('Entrenamiento recomendado'),
                  subtitle: t('Rutinas de 10 a 60 min'),
                  onTap: () => _push(RoutineScreen(authService: widget.authService, repositories: widget.repositories)),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _GlyphTile(
                  glyph: 'oido',
                  color: AppColors.aqua,
                  title: t('Entrenamiento auditivo'),
                  subtitle: t('Intervalos y acordes'),
                  onTap: () => _push(const EarTrainingScreen()),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _GlyphTile(
                  glyph: 'progreso',
                  color: AppColors.pink,
                  title: t('Progreso personal'),
                  subtitle: t('Nivel, estadísticas y logros'),
                  onTap: () => _push(const AcademyStatsScreen()),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _LabCard(onTap: () => _push(AnatomyLabScreen(authService: widget.authService, repositories: widget.repositories))),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _BigTile(
                  icon: Icons.person_outline,
                  color: AppColors.pink,
                  title: t('Cantantes con una voz similar a la tuya'),
                  onTap: () => _push(SimilarSingersScreen(authService: widget.authService, repositories: widget.repositories)),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _BigTile(
                  icon: Icons.library_music,
                  color: AppColors.amber,
                  title: t('Combiná tus artistas favoritos'),
                  onTap: () => _push(CombineSingersScreen(authService: widget.authService, repositories: widget.repositories)),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(t('CATEGORÍAS'), style: AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 3)),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < academyCategories.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _CategoryTile(
                number: i + 1,
                cat: academyCategories[i],
                progress: _progress,
                onTap: () => _openCategory(academyCategories[i]),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.verified_outlined, size: 18, color: AppColors.textTertiary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(t(academySafety), style: text.bodySmall?.copyWith(color: AppColors.textTertiary))),
            ],
          ),
        ],
      ),
    );
  }
}

/// Curso paso a paso: lo primero para quien empieza.
class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.done, required this.onTap});
  final Set<String> done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final all = CourseProgress.allLessons;
    final n = all.where((l) => done.contains(l.id)).length;
    final next = CourseProgress.next(done);
    return PremiumCard(
      accent: AppColors.aqua,
      sheen: true,
      halo: true,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const TechBadge('escala', color: AppColors.aqua, size: 48),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('CURSO · PASO A PASO'), style: AppTypography.mono(size: 10, color: AppColors.aqua, letterSpacing: 2.4)),
                    Text(t('Aprendé a cantar desde cero'), style: text.titleMedium),
                    Text(
                      n == 0
                          ? t('{m} módulos · {l} lecciones. Si nunca estudiaste canto, empezá acá.', {'m': singingCourse.length, 'l': all.length})
                          : next == null
                          ? t('¡Curso completado!')
                          : t('Siguiente: {x}', {'x': t(next.title)}),
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
              Text('${(n * 100 / all.length).round()}%', style: AppTypography.statNumber(size: 18)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(value: n / all.length, minHeight: 5, backgroundColor: AppColors.bgPrimary),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta del laboratorio 3D (modo PRO).
class _LabCard extends StatelessWidget {
  const _LabCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PremiumCard(
      accent: AppColors.blue,
      sheen: true,
      onTap: onTap,
      child: Row(
        children: [
          const TechBadge('anatomia', color: AppColors.blue, size: 46),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(t('LABORATORIO DE LA VOZ'), style: AppTypography.mono(size: 10, color: AppColors.blue, letterSpacing: 2))),
                    const SizedBox(width: 6),
                    const AccentTag(label: 'DEMO'),
                  ],
                ),
                const SizedBox(height: 2),
                Text(t('Cómo funcionan la respiración, la laringe y la boca en cada técnica'), style: text.titleSmall),
                Text(
                  t('Versión demo · hombre y mujer ilustrados · {n} técnicas animadas', {'n': labTechs.length}),
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}

class _GlyphTile extends StatelessWidget {
  const _GlyphTile({required this.glyph, required this.color, required this.title, required this.subtitle, required this.onTap});
  final String glyph;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PremiumCard(
    accent: color,
    onTap: onTap,
    padding: const EdgeInsets.all(AppSpacing.md),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 104),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TechBadge(glyph, color: color, size: 42),
          const SizedBox(height: 10),
          Text(title, style: Theme.of(context).textTheme.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
        ],
      ),
    ),
  );
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.number, required this.cat, required this.progress, required this.onTap});
  final int number;
  final AcademyCategory cat;
  final Map<String, TechProgress> progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final practiced = cat.techIds.where((id) => progress[id]?.last != null).length;
    final scores = [for (final id in cat.techIds) if (progress[id]?.last != null) progress[id]!.last!];
    final avg = scores.isEmpty ? 0.0 : scores.reduce((a, b) => a + b) / scores.length / 100;
    return PremiumCard(
      accent: cat.color,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm + 2),
      child: Row(
        children: [
          SizedBox(
            width: 50,
            height: 50,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(size: const Size.square(50), painter: _RingPainter(value: avg, color: cat.color)),
                TechBadge(cat.glyph, color: cat.color, size: 40),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${number.toString().padLeft(2, '0')} · ${t(cat.name)}', style: text.titleSmall),
                Text(
                  cat.tool != null
                      ? t(cat.blurb)
                      : t('{n} técnicas · {p} practicadas', {'n': cat.techIds.length, 'p': practiced}),
                  style: text.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}

/// Las tecnicas de una categoria.
class AcademyCategoryScreen extends StatefulWidget {
  const AcademyCategoryScreen({super.key, required this.cat, required this.authService, required this.repositories});
  final AcademyCategory cat;
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<AcademyCategoryScreen> createState() => _AcademyCategoryScreenState();
}

class _AcademyCategoryScreenState extends State<AcademyCategoryScreen> {
  Map<String, TechProgress> _progress = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await TechniqueProgressStore.load();
    if (mounted) setState(() => _progress = Map.of(p));
  }

  @override
  Widget build(BuildContext context) {
    final cat = widget.cat;
    final text = Theme.of(context).textTheme;
    return AuroraScaffold(
      title: t(cat.name),
      eyebrow: t('Academia vocal'),
      accent: cat.color,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
        children: [
          Text(t(cat.blurb), style: text.bodyMedium?.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpacing.md),
          for (final id in cat.techIds)
            if (TechniqueAcademy.byId(id) case final tech?)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _TechniqueTile(
                  tech: tech,
                  progress: _progress[tech.id],
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TechniqueScreen(tech: tech, authService: widget.authService, repositories: widget.repositories),
                      ),
                    );
                    unawaited(_load());
                  },
                ),
              ),
        ],
      ),
    );
  }
}

class _BigTile extends StatelessWidget {
  const _BigTile({required this.icon, required this.color, required this.title, required this.onTap});
  final IconData icon;
  final Color color;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PremiumCard(
    accent: color,
    onTap: onTap,
    padding: const EdgeInsets.all(AppSpacing.md),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 96),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-0.35, -0.4),
                colors: [color.withValues(alpha: 0.5), color.withValues(alpha: 0.12)],
              ),
              border: Border.all(color: color.withValues(alpha: 0.6)),
              boxShadow: [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 14)],
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 12),
          Text(title, style: Theme.of(context).textTheme.titleSmall, maxLines: 3, overflow: TextOverflow.ellipsis),
        ],
      ),
    ),
  );
}

class _TechniqueTile extends StatelessWidget {
  const _TechniqueTile({required this.tech, required this.progress, required this.onTap});
  final Technique tech;
  final TechProgress? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final p = progress;
    return PremiumCard(
      accent: tech.color,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm + 2),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            height: 52,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size.square(52),
                  painter: _RingPainter(value: (p?.last ?? 0) / 100, color: tech.color),
                ),
                TechBadge(tech.id, color: tech.color, size: 42),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t(tech.name), style: text.titleSmall),
                Text(
                  p == null || p.last == null
                      ? t('Sin practicar')
                      : t('{nivel} · último {n}%', {'nivel': t(levelNames[p.level]), 'n': p.last}),
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
          if (tech.safety != null)
            const Padding(
              padding: EdgeInsets.only(right: 6),
              child: Text('⚠️', style: TextStyle(fontSize: 14)),
            ),
          _LevelPips(level: p?.level ?? -1, color: tech.color),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, color: AppColors.textSecondary),
        ],
      ),
    );
  }
}

/// Una tecnica: que es, como se hace, que mide la app, tu progreso y los
/// ejercicios de cada nivel (con demostracion en piano).
class TechniqueScreen extends StatefulWidget {
  const TechniqueScreen({super.key, required this.tech, required this.authService, required this.repositories});
  final Technique tech;
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<TechniqueScreen> createState() => _TechniqueScreenState();
}

class _TechniqueScreenState extends State<TechniqueScreen> {
  final _piano = PianoPlayer();
  final _synth = VoiceSynth();
  TechProgress? _progress;
  int _demoToken = 0;
  String? _playing;
  String? _synthPlaying;
  double _center = 57;

  /// Velocidad de la demostracion (1, 0.75 o 0.5).
  double _demoSpeed = 1;

  Technique get tech => widget.tech;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await TechniqueProgressStore.of(tech.id);
    final profile = await VoiceProfileStore.load();
    final lo = profile?.tessituraLow, hi = profile?.tessituraHigh;
    if (!mounted) return;
    setState(() {
      _progress = p;
      if (lo != null && hi != null) {
        _center = (lo + hi) / 2;
      } else if (profile != null) {
        _center = switch (profile.family) {
          VoiceType.bajo => 50.0,
          VoiceType.baritono => 53.0,
          VoiceType.tenor => 57.0,
          VoiceType.contralto => 62.0,
          VoiceType.mezzosoprano => 65.0,
          VoiceType.soprano => 69.0,
        };
      }
    });
  }

  @override
  void dispose() {
    _demoToken++;
    _piano.dispose();
    _synth.dispose();
    super.dispose();
  }

  /// Demostracion: el piano toca el ejercicio en tu tono.
  Future<void> _demo(String slug, TechExercise ex) async {
    final token = ++_demoToken;
    if (_playing == slug) {
      unawaited(_piano.stopAll());
      setState(() => _playing = null);
      return;
    }
    final notes = _notesFor(ex);
    final acc = ex.accompany;
    final ms = (ex.ms / _demoSpeed).round();
    PianoPlayer.preload([...notes, if (acc != null) for (var i = 0; i < acc.length; i++) notes[i] - ex.steps[i] + acc[i]]);
    setState(() => _playing = slug);
    for (var i = 0; i < notes.length; i++) {
      if (token != _demoToken || !mounted) return;
      unawaited(_piano.play(notes[i], volume: 0.85, stopAfter: Duration(milliseconds: ms)));
      if (acc != null) unawaited(_piano.play(notes[i] - ex.steps[i] + acc[i], volume: 0.45, stopAfter: Duration(milliseconds: ms)));
      await Future.delayed(Duration(milliseconds: ms));
    }
    if (token == _demoToken && mounted) setState(() => _playing = null);
  }

  /// Notas del ejercicio en tu tono (como lo vas a cantar).
  List<int> _notesFor(TechExercise ex) {
    final mid = (ex.steps.reduce(math.min) + ex.steps.reduce(math.max)) / 2 + 60;
    final shift = (_center - mid).round() - 1 + tech.bias;
    return [for (final s in ex.steps) 60 + s + shift];
  }

  /// Hoja con las notas: nombre de cada una y se pueden tocar de a una.
  void _showNotes(TechExercise ex) {
    final notes = _notesFor(ex);
    PianoPlayer.preload(notes);
    final text = Theme.of(context).textTheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bgSecondary,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t(ex.title), style: text.titleMedium),
              Text(
                t('En tu tono · {bpm} notas por minuto · tocá una nota para escucharla', {'bpm': (60000 / ex.ms).round()}),
                style: text.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < notes.length; i++)
                    ActionChip(
                      label: Text('${i + 1}. ${noteWithOctave(notes[i])}'),
                      onPressed: () => _piano.play(notes[i], volume: 0.9, stopAfter: const Duration(milliseconds: 900)),
                    ),
                ],
              ),
              if (ex.accompany != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(t('Melodía que toca el piano'), style: text.titleSmall),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i < notes.length; i++)
                      Chip(label: Text(noteWithOctave(notes[i] - ex.steps[i] + ex.accompany![i]))),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _playSynth(SynthDemo d) async {
    if (_synthPlaying == d.label) {
      await _synth.stop();
      setState(() => _synthPlaying = null);
      return;
    }
    setState(() => _synthPlaying = d.label);
    await _synth.play(d);
    await Future.delayed(Duration(milliseconds: (d.seconds * 1000).round()));
    if (mounted && _synthPlaying == d.label) setState(() => _synthPlaying = null);
  }

  /// Ejemplos sintetizados que el piano no puede tocar.
  List<SynthDemo> get _examples {
    final c = _center.round();
    final ids = categoryOfTechnique(tech.id)?.id;
    if (tech.measures.contains(TechMeasure.vibrato) || ids == 'vibrato') return [VoiceSynth.straight(c), VoiceSynth.vibrato(c)];
    if (tech.measures.contains(TechMeasure.glide)) return [VoiceSynth.glide(c - 4, c + 3), VoiceSynth.siren(c - 5, c + 7)];
    final dyn = {for (final l in tech.levels) for (final e in l) if (e.dyn != null) e.dyn!};
    return [for (final d in dyn) VoiceSynth.dynamics(c, d)];
  }

  Future<void> _practice(String slug) async {
    final found = TechniqueAcademy.lookup(slug);
    if (found != null && found.$3.guided) {
      _demoToken++;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GuidedPracticeScreen(tech: tech, exercise: found.$3)));
      unawaited(_load());
      return;
    }
    final ex = ExerciseLibrary.academyExercise(slug);
    if (ex == null) return;
    _demoToken++;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ExerciseRunScreen(exercise: ex, authService: widget.authService, repositories: widget.repositories),
      ),
    );
    unawaited(_load());
  }

  Future<void> _warmup(int minutes) => startTechRoutine(
    context,
    techIds: switch (minutes) {
      2 => ['calentamiento'],
      5 => ['calentamiento', 'resonancia', 'respiracion'],
      _ => ['calentamiento', 'respiracion', 'resonancia', 'afinacion', 'transiciones'],
    },
    title: t('Calentamiento de {m} minutos', {'m': minutes}),
    authService: widget.authService,
    repositories: widget.repositories,
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final section = AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 3);
    final p = _progress;
    return AuroraScaffold(
      title: t(tech.name),
      eyebrow: t('Academia vocal'),
      accent: tech.color,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
        children: [
          Row(
            children: [
              TechBadge(tech.id, color: tech.color, size: 76),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: Text(t(tech.summary), style: text.bodyLarge)),
            ],
          ),
          if (tech.objective != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              t('Objetivo: {x}', {'x': t(tech.objective!)}),
              style: text.bodyMedium?.copyWith(color: tech.color, fontWeight: FontWeight.w600),
            ),
          ],
          if (_examples.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            PremiumCard(
              accent: tech.color,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('ESCUCHÁ Y MIRÁ LA DIFERENCIA'), style: section),
                  const SizedBox(height: AppSpacing.sm),
                  for (final d in _examples)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => _playSynth(d),
                            icon: Icon(_synthPlaying == d.label ? Icons.stop : Icons.play_arrow_rounded, color: tech.color),
                          ),
                          SizedBox(width: 92, child: Text(t(d.label), style: text.titleSmall)),
                          Expanded(
                            child: SizedBox(
                              height: 34,
                              child: CustomPaint(painter: _SynthCurvePainter(d, tech.color)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Text(
                    t('Ejemplos sintetizados: la línea muestra la altura (y el grosor, el volumen).'),
                    style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          PremiumCard(
            accent: tech.color,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('CÓMO SE HACE'), style: section),
                const SizedBox(height: AppSpacing.sm),
                for (final h in tech.how)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('→ ${t(h)}', style: text.bodyMedium),
                  ),
                const SizedBox(height: AppSpacing.sm),
                Text(t('QUÉ MIDE LA APP'), style: section),
                const SizedBox(height: AppSpacing.sm),
                Text('• ${t('Afinación nota por nota, en tiempo real')}', style: text.bodyMedium),
                for (final m in tech.measures) Text('• ${t(_measureLabels[m]!)}', style: text.bodyMedium),
                if (tech.notMeasured != null) ...[
                  const SizedBox(height: 6),
                  Text(t(tech.notMeasured!), style: text.bodySmall?.copyWith(color: AppColors.textTertiary)),
                ],
              ],
            ),
          ),
          if (tech.safety != null) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.verified_outlined, color: AppColors.warning),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(t(tech.safety!), style: text.bodyMedium)),
                ],
              ),
            ),
          ],
          if (p != null && p.scores.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            PremiumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('TU PROGRESO'), style: section),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    t('{nivel} · mejor {b}% · {n} prácticas', {'nivel': t(levelNames[p.level]), 'b': p.best, 'n': p.sessions}),
                    style: text.titleSmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    height: 56,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final s in p.scores)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text('$s', style: AppTypography.mono(size: 8.5, color: AppColors.textSecondary)),
                                  const SizedBox(height: 2),
                                  Container(
                                    height: 40 * (s.clamp(5, 100) / 100),
                                    decoration: BoxDecoration(
                                      color: s >= 80 ? AppColors.success : (s >= 55 ? tech.color : AppColors.warning),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (tech.id == 'calentamiento') ...[
            const SizedBox(height: AppSpacing.md),
            Text(t('SEGÚN TU TIEMPO'), style: section),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final m in [2, 5, 10])
                  ActionChip(
                    avatar: const Icon(Icons.event, size: 16),
                    label: Text(t('{m} min', {'m': m})),
                    onPressed: () => _warmup(m),
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          PremiumCard(
            accent: AppColors.blue,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AnatomyLabScreen(
                  animId: Anim3DRegistry.forExercise(tech.id, p?.level ?? 0),
                  techId: tech.id,
                  authService: widget.authService,
                  repositories: widget.repositories,
                ),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            child: Row(
              children: [
                const TechBadge('anatomia', color: AppColors.blue, size: 34, glow: false),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t('LABORATORIO ANATÓMICO · PRO'), style: AppTypography.mono(size: 9, color: AppColors.blue, letterSpacing: 1.6)),
                      Text(
                        t('Ver {x} en el cuerpo ({z})', {'x': t(labTechFor(tech.id).title), 'z': t(labTechFor(tech.id).zone)}),
                        style: text.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.textSecondary),
              ],
            ),
          ),
          if (!tech.guidedOnly) ...[
            const SizedBox(height: AppSpacing.md),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                Text(t('VELOCIDAD DE LA DEMOSTRACIÓN'), style: section),
                for (final v in const [1.0, 0.75, 0.5])
                  Padding(
                    padding: EdgeInsets.zero,
                    child: ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text('${(v * 100).round()}%'),
                      selected: _demoSpeed == v,
                      onSelected: (_) => setState(() => _demoSpeed = v),
                    ),
                  ),
              ],
            ),
          ],
          for (var l = 0; l < tech.levels.length; l++) ...[
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Text(t(levelNames[l]).toUpperCase(), style: section),
                if (p != null && p.level == l) ...[
                  const SizedBox(width: AppSpacing.sm),
                  AccentTag(label: t('TU NIVEL')),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            for (var i = 0; i < tech.levels[l].length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _ExerciseRow(
                  ex: tech.levels[l][i],
                  color: tech.color,
                  locked: l > (p?.level ?? TechniqueProgressStore.defaultLevel()) + 1,
                  playing: _playing == TechniqueAcademy.slugFor(tech.id, l, i),
                  onDemo: () => _demo(TechniqueAcademy.slugFor(tech.id, l, i), tech.levels[l][i]),
                  onNotes: () => _showNotes(tech.levels[l][i]),
                  onPractice: () => _practice(TechniqueAcademy.slugFor(tech.id, l, i)),
                  onLocked: () => ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        t('Se desbloquea al subir de nivel: dos prácticas de 82% o más en {nivel}.', {'nivel': t(levelNames[l - 1])}),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({
    required this.ex,
    required this.color,
    required this.locked,
    required this.playing,
    required this.onDemo,
    required this.onNotes,
    required this.onPractice,
    required this.onLocked,
  });
  final TechExercise ex;
  final Color color;
  final bool locked;
  final bool playing;
  final VoidCallback onDemo;
  final VoidCallback onNotes;
  final VoidCallback onPractice;
  final VoidCallback onLocked;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final drill = ex.drill;
    final meta = drill != null
        ? t('Guiado · {m} min · sin micrófono', {'m': (drill.seconds / 60).toStringAsFixed(drill.seconds < 120 ? 1 : 0)})
        : t('{n} notas · {bpm} por minuto · ~{s} s', {
            'n': ex.steps.length,
            'bpm': (60000 / ex.ms).round(),
            's': (ex.steps.length * ex.ms / 1000).toStringAsFixed(ex.steps.length * ex.ms < 10000 ? 1 : 0),
          });
    return Opacity(
      opacity: locked ? 0.55 : 1,
      child: PremiumCard(
        accent: color,
        onTap: locked ? onLocked : (drill == null ? onNotes : null),
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.xs, AppSpacing.sm),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 40,
              padding: const EdgeInsets.all(5),
              margin: const EdgeInsets.only(right: AppSpacing.sm),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: color.withValues(alpha: 0.25)),
              ),
              child: drill != null
                  ? const Center(child: TechGlyph('rutina', size: 22))
                  : CustomPaint(painter: _ContourPainter(ex.steps, color)),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t(ex.title), style: text.titleSmall),
                  const SizedBox(height: 2),
                  Text(t(ex.tip), style: text.bodySmall),
                  const SizedBox(height: 2),
                  Text(meta, style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary)),
                ],
              ),
            ),
            if (locked)
              const Padding(padding: EdgeInsets.all(12), child: Icon(Icons.lock_outline, color: AppColors.textSecondary))
            else ...[
              if (drill == null)
                IconButton(
                  tooltip: t('Escuchar demostración'),
                  onPressed: onDemo,
                  icon: Icon(playing ? Icons.stop : Icons.play_arrow_rounded, color: color),
                ),
              IconButton.filled(
                tooltip: drill == null ? t('Practicar') : t('Empezar'),
                style: IconButton.styleFrom(backgroundColor: color.withValues(alpha: 0.22)),
                onPressed: onPractice,
                icon: Icon(drill == null ? Icons.mic : Icons.play_arrow_rounded, color: color),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Curva de altura de un ejemplo sintetizado (grosor = volumen).
class _SynthCurvePainter extends CustomPainter {
  _SynthCurvePainter(this.demo, this.color);
  final SynthDemo demo;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 90;
    final c = demo.curve(n);
    final lo = c.reduce(math.min) - 1, hi = c.reduce(math.max) + 1;
    for (var i = 1; i < n; i++) {
      final x0 = (i - 1) / (n - 1) * size.width, x1 = i / (n - 1) * size.width;
      double y(double m) => size.height - (m - lo) / (hi - lo) * size.height;
      final amp = demo.ampAt?.call(demo.seconds * i / (n - 1)) ?? 0.6;
      canvas.drawLine(Offset(x0, y(c[i - 1])), Offset(x1, y(c[i])), Paint()
        ..strokeWidth = 1 + amp * 3
        ..strokeCap = StrokeCap.round
        ..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _SynthCurvePainter o) => o.demo != demo;
}

/// Anillo de progreso alrededor de la insignia (ultimo puntaje).
class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.color});
  final double value;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - 2);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = color.withValues(alpha: 0.12));
    if (value <= 0) return;
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value.clamp(0.0, 1.0), false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(colors: [color.withValues(alpha: 0.5), color, Colors.white]).createShader(r));
  }

  @override
  bool shouldRepaint(covariant _RingPainter o) => o.value != value || o.color != color;
}

/// Tres puntitos: el nivel alcanzado en la tecnica.
class _LevelPips extends StatelessWidget {
  const _LevelPips({required this.level, required this.color});
  final int level;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < 3; i++)
        Container(
          width: 6,
          height: 6 + i * 3.0,
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          decoration: BoxDecoration(
            color: i <= level ? color : color.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(3),
            boxShadow: i <= level ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 4)] : null,
          ),
        ),
    ],
  );
}

/// La forma de la melodia del ejercicio (puntos unidos).
class _ContourPainter extends CustomPainter {
  _ContourPainter(this.steps, this.color);
  final List<int> steps;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (steps.isEmpty) return;
    final lo = steps.reduce(math.min), hi = steps.reduce(math.max);
    final span = math.max(4, hi - lo);
    Offset at(int i) => Offset(
      steps.length == 1 ? size.width / 2 : i * size.width / (steps.length - 1),
      size.height - (steps[i] - lo + (span - (hi - lo)) / 2) / span * size.height,
    );
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < steps.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round
      ..color = color.withValues(alpha: 0.7));
    for (var i = 0; i < steps.length; i++) {
      canvas.drawCircle(at(i), steps.length > 9 ? 1.6 : 2.3, Paint()..color = Colors.white);
    }
    if (steps.length == 1) {
      canvas.drawLine(Offset(4, at(0).dy), Offset(size.width - 4, at(0).dy), Paint()
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _ContourPainter o) => o.steps != steps || o.color != color;
}
