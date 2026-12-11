import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/academy_log.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/singing_course.dart';
import '../services/technique_academy.dart';
import '../widgets/tech_glyph.dart';
import 'academy_screen.dart';
import 'ear_training_screen.dart';

/// Curso "Aprendé a cantar desde cero": modulos y lecciones en orden, como
/// un camino. Cada leccion se completa practicando y respondiendo bien.
class CourseScreen extends StatefulWidget {
  const CourseScreen({super.key, required this.authService, required this.repositories});
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<CourseScreen> createState() => _CourseScreenState();
}

class _CourseScreenState extends State<CourseScreen> {
  Set<String> _done = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await CourseProgress.load();
    if (mounted) setState(() => _done = Set.of(d));
  }

  Future<void> _open(CourseLesson l) async {
    if (!CourseProgress.unlocked(l, _done)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('Completá la lección anterior para abrir esta.'))));
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => LessonScreen(lesson: l, authService: widget.authService, repositories: widget.repositories)),
    );
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final all = CourseProgress.allLessons;
    final next = CourseProgress.next(_done);
    final doneCount = all.where((l) => _done.contains(l.id)).length;
    return AuroraScaffold(
      title: t('Aprendé a cantar'),
      eyebrow: t('Curso'),
      accent: AppColors.aqua,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
        children: [
          Text(
            t('Un camino paso a paso: cada lección te explica algo, lo practicás con la app midiendo tu voz y comprobás que lo entendiste.'),
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          PremiumCard(
            accent: AppColors.aqua,
            sheen: true,
            halo: true,
            onTap: next == null ? null : () => _open(next),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        next == null ? t('¡CURSO COMPLETADO!') : t('CONTINUÁ DONDE QUEDASTE'),
                        style: AppTypography.mono(size: 10, color: AppColors.aqua, letterSpacing: 2),
                      ),
                    ),
                    Text('$doneCount/${all.length}', style: AppTypography.statNumber(size: 18)),
                  ],
                ),
                const SizedBox(height: 6),
                if (next != null)
                  Text(t(next.title), style: text.titleLarge)
                else
                  Text(t('Terminaste las {n} lecciones. Seguí con tu plan diario y la academia.', {'n': all.length}), style: text.titleSmall),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(value: doneCount / all.length, minHeight: 6, backgroundColor: AppColors.bgPrimary),
                ),
                if (next != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  GradientButton(label: doneCount == 0 ? t('EMPEZAR EL CURSO') : t('SEGUIR'), icon: Icons.play_arrow_rounded, onPressed: () => _open(next)),
                ],
              ],
            ),
          ),
          for (var m = 0; m < singingCourse.length; m++) ...[
            const SizedBox(height: AppSpacing.lg),
            _ModuleHeader(number: m + 1, module: singingCourse[m], done: singingCourse[m].lessons.where((l) => _done.contains(l.id)).length),
            const SizedBox(height: AppSpacing.sm),
            for (var i = 0; i < singingCourse[m].lessons.length; i++)
              _LessonNode(
                lesson: singingCourse[m].lessons[i],
                done: _done.contains(singingCourse[m].lessons[i].id),
                current: next?.id == singingCourse[m].lessons[i].id,
                locked: !CourseProgress.unlocked(singingCourse[m].lessons[i], _done),
                last: i == singingCourse[m].lessons.length - 1,
                onTap: () => _open(singingCourse[m].lessons[i]),
              ),
          ],
        ],
      ),
    );
  }
}

class _ModuleHeader extends StatelessWidget {
  const _ModuleHeader({required this.number, required this.module, required this.done});
  final int number;
  final CourseModule module;
  final int done;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final complete = done == module.lessons.length;
    final c = complete ? AppColors.success : AppColors.violet;
    return Row(
      children: [
        TechBadge(module.glyph, color: c, size: 44),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('MÓDULO {n} · {d}/{t}', {'n': number, 'd': done, 't': module.lessons.length}), style: AppTypography.mono(size: 9.5, color: c, letterSpacing: 2)),
              Text(t(module.title), style: text.titleMedium),
              Text(t(module.goal), style: text.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

/// Un paso del camino: circulo (hecho / actual / bloqueado) y linea.
class _LessonNode extends StatelessWidget {
  const _LessonNode({required this.lesson, required this.done, required this.current, required this.locked, required this.last, required this.onTap});
  final CourseLesson lesson;
  final bool done;
  final bool current;
  final bool locked;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = done ? AppColors.success : (current ? AppColors.aqua : (locked ? AppColors.outline : AppColors.violet));
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 44,
              child: Column(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done ? c : c.withValues(alpha: current ? 0.25 : 0.1),
                      border: Border.all(color: c, width: current ? 2 : 1.2),
                      boxShadow: current ? [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 12)] : null,
                    ),
                    child: Icon(
                      done ? Icons.check_rounded : (locked ? Icons.lock_outline : Icons.play_arrow_rounded),
                      size: 16,
                      color: done ? AppColors.bgPrimary : c,
                    ),
                  ),
                  if (!last) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 3), color: c.withValues(alpha: 0.35))),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 0, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t(lesson.title), style: text.titleSmall?.copyWith(color: locked ? AppColors.textTertiary : null)),
                    Text(
                      t('{m} min · aprendé, practicá y comprobá', {'m': lesson.minutes}),
                      style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Una leccion: 1 aprendé, 2 practicá, 3 comprobá.
class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.lesson, required this.authService, required this.repositories});
  final CourseLesson lesson;
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  int? _answer;
  bool _practiced = false;
  bool _alreadyDone = false;

  CourseLesson get l => widget.lesson;

  @override
  void initState() {
    super.initState();
    _check();
  }

  /// Practicado = hay al menos una practica de alguna de sus tecnicas.
  Future<void> _check() async {
    final log = await AcademyLog.load();
    final done = await CourseProgress.load();
    final ok = l.practice.isEmpty && !l.ear ||
        log.any((e) => l.practice.contains(e.tech) || (l.ear && e.tech.startsWith('oido')));
    if (mounted) {
      setState(() {
        _practiced = ok;
        _alreadyDone = done.contains(l.id);
      });
    }
  }

  Future<void> _practice(Widget? screen, {String? techId}) async {
    if (techId != null) {
      await practiceNow(context, techId: techId, authService: widget.authService, repositories: widget.repositories);
    } else if (screen != null) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    }
    await _check();
  }

  Future<void> _complete() async {
    await CourseProgress.complete(l.id);
    if (!mounted) return;
    final next = CourseProgress.next(await CourseProgress.load());
    if (!mounted) return;
    if (next == null) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => LessonScreen(lesson: next, authService: widget.authService, repositories: widget.repositories)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final section = AppTypography.mono(size: 10, color: AppColors.aqua, letterSpacing: 2.4);
    final module = singingCourse.firstWhere((m) => m.lessons.contains(l));
    final right = _answer == l.quiz.correct;
    final canComplete = right && _practiced;
    return AuroraScaffold(
      title: t(l.title),
      eyebrow: t('Módulo {n} · {m}', {'n': singingCourse.indexOf(module) + 1, 'm': t(module.title)}),
      accent: AppColors.aqua,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
        children: [
          _Steps(practiced: _practiced, answered: right, done: _alreadyDone),
          const SizedBox(height: AppSpacing.md),
          Text(t('1 · APRENDÉ'), style: section),
          const SizedBox(height: AppSpacing.sm),
          for (final p in l.theory)
            Padding(padding: const EdgeInsets.only(bottom: AppSpacing.sm), child: Text(t(p), style: text.bodyLarge)),
          PremiumCard(
            accent: AppColors.aqua,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('LO CLAVE'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 2)),
                const SizedBox(height: 6),
                for (final k in l.keys)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(padding: EdgeInsets.only(top: 3), child: Icon(Icons.check_circle, size: 15, color: AppColors.aqua)),
                        const SizedBox(width: 8),
                        Expanded(child: Text(t(k), style: text.bodyMedium)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('ERRORES COMUNES'), style: AppTypography.mono(size: 9, color: AppColors.warning, letterSpacing: 2)),
                const SizedBox(height: 6),
                for (final m in l.mistakes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('✕ ${t(m)}', style: text.bodyMedium),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Text(t('2 · PRACTICÁ'), style: section),
              const SizedBox(width: 8),
              if (_practiced) const Icon(Icons.check_circle, size: 16, color: AppColors.success),
            ],
          ),
          const SizedBox(height: 4),
          Text(t('La app escucha tu voz y te corrige. Con un ejercicio alcanza para seguir.'), style: text.bodySmall),
          const SizedBox(height: AppSpacing.sm),
          for (final id in l.practice)
            if (TechniqueAcademy.byId(id) case final tech?)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: PremiumCard(
                  accent: tech.color,
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.sm, AppSpacing.sm),
                  child: Row(
                    children: [
                      TechBadge(tech.id, color: tech.color, size: 40),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t(tech.name), style: text.titleSmall),
                            TextButton(
                              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 28), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                              onPressed: () => _practice(TechniqueScreen(tech: tech, authService: widget.authService, repositories: widget.repositories)),
                              child: Text(t('Ver la técnica completa'), style: text.bodySmall?.copyWith(color: tech.color)),
                            ),
                          ],
                        ),
                      ),
                      IconButton.filled(
                        tooltip: t('Practicar'),
                        style: IconButton.styleFrom(backgroundColor: tech.color.withValues(alpha: 0.25)),
                        onPressed: () => _practice(null, techId: tech.id),
                        icon: Icon(tech.guidedOnly ? Icons.play_arrow_rounded : Icons.mic, color: tech.color),
                      ),
                    ],
                  ),
                ),
              ),
          if (l.ear)
            PremiumCard(
              accent: AppColors.aqua,
              onTap: () => _practice(const EarTrainingScreen()),
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  const TechBadge('oido', color: AppColors.aqua, size: 40),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(t('Entrenamiento auditivo'), style: text.titleSmall)),
                  const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          Text(t('3 · COMPROBÁ'), style: section),
          const SizedBox(height: AppSpacing.sm),
          Text(t(l.quiz.question), style: text.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < l.quiz.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _QuizOption(
                label: t(l.quiz.options[i]),
                state: _answer == null ? 0 : (i == l.quiz.correct && _answer == i ? 1 : (_answer == i ? -1 : 0)),
                onTap: () => setState(() => _answer = i),
              ),
            ),
          if (_answer != null)
            AnimatedSwitcher(
              duration: AppMotion.normal,
              child: Text(
                right ? '✓ ${t(l.quiz.why)}' : t('No es esa. Volvé a leer "Lo clave" y probá otra vez.'),
                key: ValueKey(right),
                style: text.bodyMedium?.copyWith(color: right ? AppColors.success : AppColors.warning),
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          if (_alreadyDone && !canComplete)
            Text(t('Ya completaste esta lección. Podés repasarla cuando quieras.'), style: text.bodySmall, textAlign: TextAlign.center)
          else ...[
            GradientButton(
              label: canComplete ? t('COMPLETAR Y SEGUIR') : t('COMPLETAR LECCIÓN'),
              icon: Icons.check_rounded,
              onPressed: canComplete ? _complete : null,
            ),
            if (!canComplete) ...[
              const SizedBox(height: 6),
              Text(
                !_practiced && !right
                    ? t('Para completarla: practicá un ejercicio y respondé bien la pregunta.')
                    : !_practiced
                    ? t('Te falta practicar un ejercicio de esta lección.')
                    : t('Te falta responder bien la pregunta.'),
                textAlign: TextAlign.center,
                style: text.bodySmall,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.practiced, required this.answered, required this.done});
  final bool practiced;
  final bool answered;
  final bool done;

  @override
  Widget build(BuildContext context) {
    Widget step(String label, bool ok) => Expanded(
      child: Column(
        children: [
          AnimatedContainer(
            duration: AppMotion.normal,
            height: 5,
            decoration: BoxDecoration(
              color: ok ? AppColors.success : AppColors.outline,
              borderRadius: BorderRadius.circular(3),
              boxShadow: ok ? const [BoxShadow(color: AppColors.success, blurRadius: 6)] : null,
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: AppTypography.mono(size: 9, color: ok ? AppColors.success : AppColors.textTertiary, letterSpacing: 1.4)),
        ],
      ),
    );
    return Row(
      children: [
        step(t('APRENDÉ'), true),
        const SizedBox(width: 6),
        step(t('PRACTICÁ'), practiced || done),
        const SizedBox(width: 6),
        step(t('COMPROBÁ'), answered || done),
      ],
    );
  }
}

class _QuizOption extends StatelessWidget {
  const _QuizOption({required this.label, required this.state, required this.onTap});
  final String label;

  /// 1 correcta elegida, -1 elegida y mal, 0 neutra.
  final int state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = state == 1 ? AppColors.success : (state == -1 ? AppColors.error : AppColors.outline);
    return Material(
      color: c.withValues(alpha: state == 0 ? 0.08 : 0.18),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.md), border: Border.all(color: c.withValues(alpha: 0.6))),
          child: Row(
            children: [
              Expanded(child: Text(label, style: Theme.of(context).textTheme.titleSmall)),
              if (state != 0) Icon(state == 1 ? Icons.check_circle : Icons.close, color: c, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
