import 'dart:math' as math;

import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/exercise_library.dart';
import '../services/singer_info_store.dart';
import '../widgets/tech_glyph.dart';
import 'academy_screen.dart';
import 'exercise_run_screen.dart';

/// Categoria de practica: nombre, descripcion corta, icono y color.
class _Category {
  const _Category(this.kind, this.label, this.hint, this.icon, this.color);
  final ExerciseKind kind;
  final String label;
  final String hint;
  final IconData icon;
  final Color color;
}

const _categories = [
  _Category(ExerciseKind.patronMelodico, 'Calentar', 'Vocalizaciones para arrancar', Icons.music_note, AppColors.aqua),
  _Category(
    ExerciseKind.sostenerNota,
    'Largas',
    'Notas largas: afinación y aire sostenidos',
    Icons.graphic_eq,
    AppColors.blue,
  ),
  _Category(ExerciseKind.repetirNotas, 'Repetir', 'Escuchá y repetí', Icons.record_voice_over, AppColors.violet),
  _Category(ExerciseKind.intervalos, 'Intervalos', 'Saltos entre notas', Icons.trending_up, Color(0xFFFF8FCB)),
  _Category(ExerciseKind.escalas, 'Escalas', 'Subir y bajar con precisión', Icons.insights, AppColors.warning),
  _Category(ExerciseKind.arpegios, 'Arpegios', 'Acordes nota por nota', Icons.piano, AppColors.flat),
];

_Category _categoryOf(ExerciseKind kind) => _categories.firstWhere((c) => c.kind == kind);

/// Icono dibujado de cada categoria (no depende de la fuente de iconos).
String _glyphOf(ExerciseKind? kind) => switch (kind) {
  ExerciseKind.patronMelodico => 'calentamiento',
  ExerciseKind.sostenerNota => 'respiracion',
  ExerciseKind.repetirNotas => 'fraseo',
  ExerciseKind.intervalos => 'glissando',
  ExerciseKind.escalas => 'agilidad',
  ExerciseKind.arpegios => 'runs',
  null => 'nota',
};

class ExerciseListScreen extends StatefulWidget {
  const ExerciseListScreen({super.key, required this.authService, required this.repositories});

  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<ExerciseListScreen> createState() => _ExerciseListScreenState();
}

class _ExerciseListScreenState extends State<ExerciseListScreen> {
  late final Future<List<Exercise>> _future = _load();

  /// null = todas las categorias.
  ExerciseKind? _category;

  /// null = todos los niveles.
  ExerciseLevel? _level;

  /// Los del servidor + la biblioteca de la app (sin repetir titulos).
  Future<List<Exercise>> _load() async {
    var remote = <Exercise>[];
    try {
      remote = await widget.repositories.exercise.fetchAll();
    } catch (_) {}
    final titles = remote.map((e) => e.title.toLowerCase()).toSet();
    return [...remote, ...ExerciseLibrary.all().where((e) => !titles.contains(e.title.toLowerCase()))];
  }

  void _open(Exercise exercise, {List<Exercise> queue = const []}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ExerciseRunScreen(
          exercise: exercise,
          queue: queue,
          authService: widget.authService,
          repositories: widget.repositories,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const AmbientOrb(color: AppColors.aqua, top: -180, right: -100, size: 380, opacity: 0.24),
          const AmbientOrb(
            color: AppColors.violet,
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
            child: FutureBuilder<List<Exercise>>(
              future: _future,
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final exercises = snapshot.data!;
                final shown =
                    exercises
                        .where(
                          (e) =>
                              (_category == null || e.kind == _category) &&
                              (_level == null || ExerciseLibrary.levelOf(e) == _level),
                        )
                        .toList()
                      ..sort((a, b) => a.difficulty.compareTo(b.difficulty));
                // Recomendado del dia: cambia cada dia, entre los mas faciles.
                final level = SingerInfoStore.cached?.level;
                final pick = ExerciseLibrary.todayPick(exercises, level);
                final routine = ExerciseLibrary.routine(level);

                return CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.md),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'StarsVoice',
                                  style: AppTypography.mono(
                                    size: 10.5,
                                    letterSpacing: 3,
                                    color: const Color(0xFF9FF3E6),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const EqualizerBars(bars: 4, height: 10, barWidth: 2.5),
                              ],
                            ),
                            const SizedBox(height: 4),
                            GradientTitle(
                              t('Entrenar'),
                              accent: AppColors.aqua,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 2),
                            RichText(
                              text: TextSpan(
                                style: Theme.of(context).textTheme.bodySmall,
                                children: [
                                  TextSpan(text: '${t('{n} ejercicios', {'n': exercises.length})} '),
                                  TextSpan(
                                    text: t('ajustados a tu voz'),
                                    style: AppTypography.serifItalic(size: 14, color: AppColors.aqua),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_category == null)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
                        sliver: SliverToBoxAdapter(
                          child: FadeSlideIn(
                            child: _AcademyCard(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AcademyScreen(authService: widget.authService, repositories: widget.repositories),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (pick != null && _category == null)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
                        sliver: SliverToBoxAdapter(
                          child: FadeSlideIn(
                            child: _TodayCard(exercise: pick, onTap: () => _open(pick)),
                          ),
                        ),
                      ),
                    if (routine.isNotEmpty && _category == null)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
                        sliver: SliverToBoxAdapter(
                          child: FadeSlideIn(
                            delay: const Duration(milliseconds: 80),
                            child: _RoutineCard(
                              exercises: routine,
                              level: level ?? ExerciseLevel.principiante,
                              onTap: () => _open(routine.first, queue: routine.skip(1).toList()),
                            ),
                          ),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 104,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                          scrollDirection: Axis.horizontal,
                          itemCount: _categories.length + 1,
                          separatorBuilder: (_, __) => const SizedBox(width: 10),
                          itemBuilder: (context, i) {
                            if (i == 0) {
                              return _CategoryTile(
                                label: t('Todos'),
                                count: exercises.length,
                                glyph: _glyphOf(null),
                                color: Colors.white,
                                selected: _category == null,
                                onTap: () => setState(() => _category = null),
                              );
                            }
                            final c = _categories[i - 1];
                            return _CategoryTile(
                              label: t(c.label),
                              count: exercises.where((e) => e.kind == c.kind).length,
                              glyph: _glyphOf(c.kind),
                              color: c.color,
                              selected: _category == c.kind,
                              onTap: () => setState(() => _category = c.kind),
                            );
                          },
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 44,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 10, AppSpacing.lg, 0),
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final level in <ExerciseLevel?>[null, ...ExerciseLevel.values])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: _LevelPill(
                                  label: level == null ? t('Todos') : ExerciseLibrary.levelLabel(level),
                                  selected: _level == level,
                                  onTap: () => setState(() => _level = level),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (_category != null)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
                        sliver: SliverToBoxAdapter(
                          child: Text(
                            t(_categoryOf(_category!).hint),
                            style: AppTypography.serifItalic(size: 18, color: AppColors.textSecondary),
                          ),
                        ),
                      ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xxl),
                      sliver: SliverList.separated(
                        itemCount: shown.length,
                        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, i) {
                          final exercise = shown[i];
                          return FadeSlideIn(
                            delay: Duration(milliseconds: math.min(30 * i, 240)),
                            child: _ExerciseCard(exercise: exercise, onTap: () => _open(exercise)),
                          );
                        },
                      ),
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

/// El ejercicio recomendado del dia, grande y con halo.
class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.exercise, required this.onTap});
  final Exercise exercise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = _categoryOf(exercise.kind);
    final notes = (exercise.targetPattern['notes'] as List).cast<int>();
    return PremiumCard(
      accent: c.color,
      elevated: true,
      halo: true,
      sheen: true,
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('PARA HOY'), style: AppTypography.mono(size: 10, color: AppColors.aqua, letterSpacing: 2.6)),
                const SizedBox(height: 6),
                Text(
                  ExerciseLibrary.displayTitle(exercise),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.serifItalic(size: 24, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  '${t(c.label)} · ${ExerciseLibrary.estimatedSeconds(exercise)} s',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 34,
                  child: _Contour(notes: notes, color: c.color),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.gradientPrimary,
              boxShadow: [BoxShadow(color: AppColors.violet.withValues(alpha: 0.5), blurRadius: 22)],
            ),
            child: const Icon(Icons.play_arrow_rounded, color: Color(0xFF06101A), size: 32),
          ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.label,
    required this.count,
    required this.glyph,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final String glyph;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.normal,
        curve: AppMotion.curve,
        width: 96,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [color.withValues(alpha: 0.35), AppColors.card],
                )
              : null,
          color: selected ? null : AppColors.card.withValues(alpha: 0.85),
          border: Border.all(color: selected ? color.withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.06)),
          boxShadow: selected ? [BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 16)] : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TechGlyph(glyph, size: 24, color: color),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Colors.white),
                ),
                Text('$count', style: AppTypography.mono(size: 10, color: AppColors.textTertiary)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({required this.exercise, required this.onTap});
  final Exercise exercise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = _categoryOf(exercise.kind);
    final notes = (exercise.targetPattern['notes'] as List).cast<int>();
    return PremiumCard(
      accent: c.color,
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      child: Row(
        children: [
          TechBadge(_glyphOf(exercise.kind), color: c.color, size: 46),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ExerciseLibrary.displayTitle(exercise),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _Dots(level: exercise.difficulty, color: c.color),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        [
                          if (ExerciseLibrary.info(exercise) case final info?) t(info.focus).toUpperCase(),
                          t(notes.length == 1 ? '{n} nota · {s} s' : '{n} notas · {s} s', {
                            'n': notes.length,
                            's': ExerciseLibrary.estimatedSeconds(exercise),
                          }),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.mono(size: 10, color: AppColors.textTertiary),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: 64,
            height: 30,
            child: _Contour(notes: notes, color: c.color),
          ),
        ],
      ),
    );
  }
}

/// Filtro de nivel: pastilla que se ilumina al elegirla.
class _LevelPill extends StatelessWidget {
  const _LevelPill({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.normal,
        curve: AppMotion.curve,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          color: selected ? AppColors.aqua.withValues(alpha: 0.18) : AppColors.card.withValues(alpha: 0.85),
          border: Border.all(color: selected ? AppColors.aqua.withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.08)),
        ),
        child: Text(
          label.toUpperCase(),
          style: AppTypography.mono(
            size: 10,
            letterSpacing: 1.4,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.level, required this.color});
  final int level;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.only(right: 3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i <= level ? color : Colors.white.withValues(alpha: 0.12),
            ),
          ),
      ],
    );
  }
}

/// La forma de la melodia del ejercicio: puntos unidos por una linea.
class _Contour extends StatelessWidget {
  const _Contour({required this.notes, required this.color});
  final List<int> notes;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _ContourPainter(notes, color));
}

class _ContourPainter extends CustomPainter {
  _ContourPainter(this.notes, this.color);
  final List<int> notes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (notes.isEmpty) return;
    final lo = notes.reduce(math.min);
    final hi = notes.reduce(math.max);
    final span = math.max(4, hi - lo);
    Offset at(int i) {
      final x = notes.length == 1 ? size.width / 2 : 4 + i / (notes.length - 1) * (size.width - 8);
      final y = size.height - 4 - (notes[i] - lo + (span - (hi - lo)) / 2) / span * (size.height - 8);
      return Offset(x, y);
    }

    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < notes.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: 0.18),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: 0.9),
    );
    final dot = Paint()..color = Colors.white;
    for (var i = 0; i < notes.length; i++) {
      canvas.drawCircle(at(i), notes.length > 10 ? 1.6 : 2.4, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _ContourPainter oldDelegate) => oldDelegate.notes != notes;
}

/// Rutina del dia: cinco ejercicios encadenados segun el nivel.
/// Entrada a la academia vocal (20 tecnicas, cantantes similares).
class _AcademyCard extends StatelessWidget {
  const _AcademyCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PremiumCard(
    accent: AppColors.pink,
    sheen: true,
    halo: true,
    onTap: onTap,
    child: Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(colors: [AppColors.pink, AppColors.violet]),
            boxShadow: [BoxShadow(color: AppColors.pink.withValues(alpha: 0.4), blurRadius: 16)],
          ),
          child: const Icon(Icons.menu_book, color: Colors.white, size: 26),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('ACADEMIA VOCAL'), style: AppTypography.mono(size: 10, color: AppColors.pink, letterSpacing: 2.6)),
              const SizedBox(height: 4),
              Text(t('Vibrato, melismas, runs, voz mixta, belting y más'), style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(
                t('20 técnicas · cantantes con tu voz · combiná artistas'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const Icon(Icons.chevron_right, color: AppColors.textSecondary),
      ],
    ),
  );
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({required this.exercises, required this.level, required this.onTap});
  final List<Exercise> exercises;
  final ExerciseLevel level;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final seconds = exercises.fold(0, (a, e) => a + ExerciseLibrary.estimatedSeconds(e));
    return PremiumCard(
      accent: AppColors.violet,
      sheen: true,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.violet.withValues(alpha: 0.18),
              border: Border.all(color: AppColors.violet.withValues(alpha: 0.5)),
            ),
            child: const Icon(Icons.playlist_play_rounded, color: AppColors.violet, size: 28),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('RUTINA DE HOY'), style: AppTypography.mono(size: 10, color: AppColors.violet, letterSpacing: 2.6)),
                const SizedBox(height: 4),
                Text(
                  t('{n} ejercicios · {m} min · {nivel}', {
                    'n': exercises.length,
                    'm': (seconds / 60).ceil(),
                    'nivel': ExerciseLibrary.levelLabel(level),
                  }),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  exercises.map(ExerciseLibrary.displayTitle).join(' → '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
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
