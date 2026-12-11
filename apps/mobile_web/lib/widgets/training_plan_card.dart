import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../screens/course_screen.dart';
import '../screens/pro_screen.dart';
import '../screens/routine_screen.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/pro_status.dart';
import '../services/singing_course.dart';
import '../services/training_plan.dart';
import 'tech_glyph.dart';

/// Calendario del plan de entrenamiento diario (Progreso): 30 dias en
/// PRO, 8 en la version gratuita.
class TrainingPlanCard extends StatefulWidget {
  const TrainingPlanCard({super.key, required this.authService, required this.repositories});
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<TrainingPlanCard> createState() => _TrainingPlanCardState();
}

class _TrainingPlanCardState extends State<TrainingPlanCard> {
  PlanState? _state;
  List<PlanDay> _days = const [];
  Set<String> _lessons = {};
  int _minutes = 15;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await TrainingPlan.load();
    final d = await TrainingPlan.days();
    final l = await CourseProgress.load();
    if (!mounted) return;
    setState(() {
      _state = s;
      _days = d;
      _lessons = l;
      _minutes = s?.minutes ?? _minutes;
      _loaded = true;
    });
  }

  Future<void> _start() async {
    final s = await TrainingPlan.start(_minutes);
    if (mounted) setState(() => _state = s);
  }

  List<CourseLesson> _dayLessons(PlanDay d) => TrainingPlan.lessonsFor(d.index, _days);
  bool _lessonsDone(PlanDay d) => _dayLessons(d).every((l) => _lessons.contains(l.id));
  bool _trained(PlanDay d) => _state?.done.contains(d.index) ?? false;

  /// Un dia esta completo con su leccion y su entrenamiento.
  bool _complete(PlanDay d) => _trained(d) && _lessonsDone(d);

  Future<void> _openLesson(PlanDay d) async {
    final pending = _dayLessons(d).where((l) => !_lessons.contains(l.id)).toList();
    final lesson = pending.isNotEmpty ? pending.first : _dayLessons(d).first;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => LessonScreen(lesson: lesson, authService: widget.authService, repositories: widget.repositories)),
    );
    final l = await CourseProgress.load();
    if (!mounted) return;
    setState(() => _lessons = l);
    if (_complete(d)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('¡Día {n} completado! Nos vemos mañana.', {'n': d.index + 1}))));
    }
  }

  void _openPro() => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => ProScreen(authService: widget.authService, repositories: widget.repositories)),
  );

  Future<void> _train(PlanDay day) async {
    final s = _state!;
    final minutes = day.rest ? math.max(5, s.minutes ~/ 2) : s.minutes;
    final since = DateTime.now();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RoutineScreen(
          authService: widget.authService,
          repositories: widget.repositories,
          initialMinutes: minutes,
          initialFocus: day.focus,
          autoBuild: true,
        ),
      ),
    );
    final practiced = await TrainingPlan.minutesSince(since);
    if (!mounted) return;
    if (TrainingPlan.enough(practiced, minutes)) {
      final n = await TrainingPlan.markDone(day.index);
      if (!mounted) return;
      setState(() => _state = n);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !_lessonsDone(day)
                ? t('¡Entrenamiento listo! Te falta la lección del día para completarlo.')
                : day.finalCheck
                ? t('¡Completaste el plan! Repetí "Descubrí tu voz" para ver cuánto avanzaste.')
                : t('¡Día {n} completado! Nos vemos mañana.', {'n': day.index + 1}),
          ),
        ),
      );
    } else if (practiced > 0.2) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t('Entrenaste {a} min. Para completar el día hacen falta al menos {b}.', {
              'a': practiced.round(),
              'b': (minutes * 0.6).ceil(),
            }),
          ),
        ),
      );
    }
  }

  void _showDay(PlanDay day, {required bool pro}) {
    final s = _state!;
    final locked = !pro && day.index >= TrainingPlan.freeDays;
    if (locked) {
      _showUpsell();
      return;
    }
    final text = Theme.of(context).textTheme;
    final date = s.start.add(Duration(days: day.index));
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bgSecondary,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  TechBadge(day.glyph, color: day.rest ? AppColors.violet : AppColors.amber, size: 46),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t('DÍA {n} · {d}/{m}', {'n': day.index + 1, 'd': date.day, 'm': date.month}),
                          style: AppTypography.mono(size: 10, color: AppColors.amber, letterSpacing: 2),
                        ),
                        Text(t(day.title), style: text.titleLarge),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(t(day.goal), style: text.bodyMedium),
              const SizedBox(height: 4),
              Text(
                t('{m} minutos · en tu nivel y en tu tono', {'m': day.rest ? math.max(5, s.minutes ~/ 2) : s.minutes}),
                style: text.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              if (day.index > s.todayIndex)
                Text(t('Se habilita ese día. ¡Paso a paso!'), style: text.bodySmall)
              else
                _DayTasks(
                  lessons: _dayLessons(day),
                  lessonsDone: _lessonsDone(day),
                  trained: _trained(day),
                  minutes: day.rest ? math.max(5, s.minutes ~/ 2) : s.minutes,
                  onLesson: () {
                    Navigator.of(ctx).pop();
                    _openLesson(day);
                  },
                  onTrain: () {
                    Navigator.of(ctx).pop();
                    _train(day);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showUpsell() {
    final text = Theme.of(context).textTheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bgSecondary,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AccentTag(label: 'PRO'),
              const SizedBox(height: AppSpacing.sm),
              Text(t('Tu plan completo de 30 días'), style: text.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              for (final b in _proBenefits)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.check_circle, size: 16, color: AppColors.amber)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(t(b), style: text.bodyMedium)),
                    ],
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              GradientButton(
                label: t('DESBLOQUEAR CON PRO'),
                icon: Icons.workspace_premium,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _openPro();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _proBenefits = [
    '30 días progresivos: fundamentos, agilidad, registros, expresión y estilo.',
    'Se adapta a tus resultados: refuerza lo que más te cuesta cada semana.',
    'Días dedicados a tu género favorito.',
    'Descansos activos para cuidar la voz.',
    'Evaluación final para ver cuánto avanzaste.',
  ];

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox(height: 80);
    return ValueListenableBuilder<bool>(
      valueListenable: ProStatus.active,
      builder: (context, pro, _) => _state == null ? _intro(pro) : _plan(pro),
    );
  }

  Widget _intro(bool pro) {
    final text = Theme.of(context).textTheme;
    return PremiumCard(
      accent: AppColors.amber,
      sheen: true,
      halo: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const TechBadge('rutina', color: AppColors.amber, size: 40),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('PLAN DIARIO PERSONALIZADO'), style: AppTypography.mono(size: 10, color: AppColors.amber, letterSpacing: 2)),
                    Text(pro ? t('30 días para entrenar tu voz') : t('8 días gratis para empezar'), style: text.titleMedium),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            t('Cada día te toca una sesión armada para tu voz, tu nivel y lo que más te cuesta. Elegí cuántos minutos por día:'),
            style: text.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 6,
            children: [
              for (final m in TrainingPlan.minuteOptions)
                ChoiceChip(label: Text(t('{m} min', {'m': m})), selected: _minutes == m, onSelected: (_) => setState(() => _minutes = m)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(child: _PlanTier(title: t('Gratis'), days: TrainingPlan.freeDays, active: !pro, color: AppColors.aqua)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: _PlanTier(title: 'PRO', days: TrainingPlan.proDays, active: pro, color: AppColors.amber)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          GradientButton(label: t('EMPEZAR MI PLAN'), icon: Icons.play_arrow_rounded, onPressed: _start),
        ],
      ),
    );
  }

  Widget _plan(bool pro) {
    final text = Theme.of(context).textTheme;
    final s = _state!;
    final total = TrainingPlan.daysFor(pro: pro);
    final todayIdx = s.todayIndex;
    final freeOver = !pro && (todayIdx >= TrainingPlan.freeDays || _days.take(TrainingPlan.freeDays).every(_complete));
    final allOver = todayIdx >= TrainingPlan.proDays || _days.every(_complete);
    final today = todayIdx >= 0 && todayIdx < _days.length && (pro || todayIdx < TrainingPlan.freeDays) ? _days[todayIdx] : null;
    final doneInRange = _days.where((d) => d.index < total && _complete(d)).length;
    return PremiumCard(
      accent: AppColors.amber,
      sheen: true,
      halo: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('TU PLAN DE ENTRENAMIENTO'), style: AppTypography.mono(size: 10, color: AppColors.amber, letterSpacing: 2)),
                    Text(
                      t('{d} de {t} días completados', {'d': doneInRange, 't': total}),
                      style: text.titleMedium,
                    ),
                  ],
                ),
              ),
              AccentTag(label: pro ? t('PRO · 30 DÍAS') : t('GRATIS · 8 DÍAS')),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(value: doneInRange / total, minHeight: 6, backgroundColor: AppColors.bgPrimary),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, c) {
              const cols = 6;
              final w = (c.maxWidth - (cols - 1) * 6) / cols;
              return Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in _days)
                    SizedBox(
                      width: w,
                      child: _DayCell(
                        day: d,
                        date: s.start.add(Duration(days: d.index)),
                        done: _complete(d),
                        partial: !_complete(d) && (_trained(d) || (_dayLessons(d).isNotEmpty && _lessonsDone(d))),
                        today: d.index == todayIdx,
                        past: d.index < todayIdx,
                        locked: !pro && d.index >= TrainingPlan.freeDays,
                        onTap: () => _showDay(d, pro: pro),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: 4,
            children: [
              _Legend(color: AppColors.success, label: t('Hecho')),
              _Legend(color: AppColors.amber, label: t('Hoy')),
              _Legend(color: AppColors.error, label: t('Pendiente')),
              if (!pro) _Legend(color: AppColors.textTertiary, label: t('PRO')),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (freeOver) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.amber.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.amber.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('Terminó tu plan gratuito de 8 días'), style: text.titleSmall),
                  const SizedBox(height: 4),
                  Text(
                    t('Desde acá seguís entrenando por tu cuenta en la Academia (técnicas y rutinas), o desbloqueá el plan completo de 30 días con PRO.'),
                    style: text.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  GradientButton(label: t('VER PLAN DE 30 DÍAS'), icon: Icons.workspace_premium, onPressed: _showUpsell),
                ],
              ),
            ),
          ] else if (allOver) ...[
            Text(t('¡Completaste los 30 días! Podés empezar un plan nuevo.'), style: text.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton(onPressed: _start, child: Text(t('Empezar un plan nuevo'))),
          ] else if (today != null) ...[
            Row(
              children: [
                TechBadge(today.glyph, color: today.rest ? AppColors.violet : AppColors.amber, size: 38),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t('HOY · DÍA {n}', {'n': today.index + 1}), style: AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 2)),
                      Text(t(today.title), style: text.titleSmall),
                      Text(t(today.goal), style: text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_complete(today))
              Row(
                children: [
                  const Icon(Icons.check_circle, color: AppColors.success),
                  const SizedBox(width: 6),
                  Expanded(child: Text(t('¡Día completo! Mañana te espera el día {n}.', {'n': today.index + 2}), style: text.bodyMedium)),
                ],
              )
            else
              _DayTasks(
                lessons: _dayLessons(today),
                lessonsDone: _lessonsDone(today),
                trained: _trained(today),
                minutes: today.rest ? math.max(5, s.minutes ~/ 2) : s.minutes,
                onLesson: () => _openLesson(today),
                onTrain: () => _train(today),
              ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Text(t('MINUTOS POR DÍA'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 2)),
              const Spacer(),
              DropdownButton<int>(
                value: TrainingPlan.minuteOptions.contains(s.minutes) ? s.minutes : TrainingPlan.minuteOptions.first,
                underline: const SizedBox(),
                dropdownColor: AppColors.bgSecondary,
                items: [for (final m in TrainingPlan.minuteOptions) DropdownMenuItem(value: m, child: Text(t('{m} min', {'m': m})))],
                onChanged: (m) async {
                  if (m == null) return;
                  final n = await TrainingPlan.setMinutes(m);
                  if (mounted) setState(() => _state = n);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.date,
    required this.done,
    this.partial = false,
    required this.today,
    required this.past,
    required this.locked,
    required this.onTap,
  });
  final PlanDay day;
  final DateTime date;
  final bool done;

  /// Hizo la leccion o el entrenamiento, pero no los dos.
  final bool partial;
  final bool today;
  final bool past;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final missed = past && !done && !locked;
    final c = locked
        ? AppColors.textTertiary
        : done
        ? AppColors.success
        : today
        ? AppColors.amber
        : missed
        ? AppColors.error
        : AppColors.blue;
    return GestureDetector(
      onTap: onTap,
      child: AspectRatio(
        aspectRatio: 0.82,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: done ? c.withValues(alpha: 0.20) : (today ? c.withValues(alpha: 0.14) : Colors.black.withValues(alpha: locked ? 0.35 : 0.22)),
            border: Border.all(color: c.withValues(alpha: today ? 0.95 : (locked ? 0.25 : 0.45)), width: today ? 2 : 1),
            boxShadow: today ? [BoxShadow(color: c.withValues(alpha: 0.45), blurRadius: 12)] : null,
          ),
          child: Stack(
            children: [
              Positioned(
                left: 6,
                top: 4,
                child: Text('${day.index + 1}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: locked ? AppColors.textTertiary : Colors.white)),
              ),
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: locked
                      ? const Icon(Icons.lock_outline, size: 16, color: AppColors.textTertiary)
                      : done
                      ? const Icon(Icons.check_rounded, size: 20, color: AppColors.success)
                      : TechGlyph(day.glyph, size: 18, color: partial ? AppColors.success : c),
                ),
              ),
              Positioned(
                right: 5,
                bottom: 3,
                child: Text('${date.day}/${date.month}', style: AppTypography.mono(size: 7.5, color: AppColors.textTertiary)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Las dos tareas del dia: la leccion del curso y el entrenamiento.
class _DayTasks extends StatelessWidget {
  const _DayTasks({
    required this.lessons,
    required this.lessonsDone,
    required this.trained,
    required this.minutes,
    required this.onLesson,
    required this.onTrain,
  });
  final List<CourseLesson> lessons;
  final bool lessonsDone;
  final bool trained;
  final int minutes;
  final VoidCallback onLesson;
  final VoidCallback onTrain;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget task(int n, String title, String sub, bool ok, String action, VoidCallback onTap, Color c) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: (ok ? AppColors.success : c).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: ok ? null : onTap,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: (ok ? AppColors.success : c).withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: ok ? AppColors.success : c.withValues(alpha: 0.25)),
                  child: ok
                      ? const Icon(Icons.check_rounded, size: 18, color: AppColors.bgPrimary)
                      : Text('$n', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: text.titleSmall),
                      Text(sub, style: text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                if (!ok) Text(action, style: AppTypography.mono(size: 10, color: c, letterSpacing: 1.2)),
              ],
            ),
          ),
        ),
      ),
    );
    return Column(
      children: [
        if (lessons.isNotEmpty)
          task(
            1,
            lessons.length == 1 ? t('Lección del día') : t('Lecciones del día ({n})', {'n': lessons.length}),
            lessons.map((l) => t(l.title)).join(' · '),
            lessonsDone,
            t('ABRIR'),
            onLesson,
            AppColors.aqua,
          ),
        task(
          lessons.isEmpty ? 1 : 2,
          t('Entrenamiento de {m} min', {'m': minutes}),
          t('Rutina en tu nivel y en tu tono'),
          trained,
          t('ENTRENAR'),
          onTrain,
          AppColors.amber,
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 8, height: 8, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
      const SizedBox(width: 4),
      Text(label, style: AppTypography.mono(size: 9, color: AppColors.textSecondary)),
    ],
  );
}

class _PlanTier extends StatelessWidget {
  const _PlanTier({required this.title, required this.days, required this.active, required this.color});
  final String title;
  final int days;
  final bool active;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.sm),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(AppRadius.md),
      color: color.withValues(alpha: active ? 0.14 : 0.05),
      border: Border.all(color: color.withValues(alpha: active ? 0.8 : 0.25), width: active ? 1.5 : 1),
    ),
    child: Column(
      children: [
        Text(title, style: AppTypography.mono(size: 10, color: color, letterSpacing: 2)),
        Text('$days', style: AppTypography.statNumber(size: 26)),
        Text(t('días de plan'), style: Theme.of(context).textTheme.bodySmall),
        if (active) Text(t('TU PLAN'), style: AppTypography.mono(size: 8, color: color, letterSpacing: 1.5)),
      ],
    ),
  );
}
