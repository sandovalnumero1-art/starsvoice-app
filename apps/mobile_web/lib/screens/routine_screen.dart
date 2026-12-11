import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/academy_log.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/routine_builder.dart';
import '../services/technique_academy.dart';
import '../widgets/tech_glyph.dart';
import 'academy_stats_screen.dart';
import 'exercise_run_screen.dart';
import 'guided_practice_screen.dart';

/// Entrenamientos personalizados: elegis duracion y objetivo, la app arma
/// la rutina en tu nivel y la seguis paso a paso (podes saltear o terminar).
class RoutineScreen extends StatefulWidget {
  const RoutineScreen({
    super.key,
    required this.authService,
    required this.repositories,
    this.initialMinutes,
    this.initialFocus,
    this.autoBuild = false,
  });
  final AuthService authService;
  final AppRepositories repositories;

  /// Para abrir una rutina ya elegida (p. ej. el dia del plan).
  final int? initialMinutes;
  final RoutineFocus? initialFocus;
  final bool autoBuild;

  @override
  State<RoutineScreen> createState() => _RoutineScreenState();
}

class _RoutineScreenState extends State<RoutineScreen> {
  late int _minutes = widget.initialMinutes ?? 20;
  late RoutineFocus _focus = widget.initialFocus ?? RoutineFocus.afinacion;

  @override
  void initState() {
    super.initState();
    if (widget.autoBuild) _build();
  }
  Routine? _routine;
  final _done = <int>{};
  DateTime? _startedAt;
  bool _building = false;

  Future<void> _build() async {
    setState(() => _building = true);
    final r = await RoutineBuilder.build(_minutes, _focus);
    if (!mounted) return;
    setState(() {
      _routine = r;
      _done.clear();
      _building = false;
    });
  }

  Future<void> _run(int i) async {
    final item = _routine!.items[i];
    _startedAt ??= DateTime.now();
    final screen = item.sung == null
        ? GuidedPracticeScreen(tech: item.tech, exercise: item.exercise)
        : ExerciseRunScreen(exercise: item.sung!, authService: widget.authService, repositories: widget.repositories);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (!mounted) return;
    setState(() => _done.add(i));
  }

  int? get _nextIndex {
    final r = _routine;
    if (r == null) return null;
    for (var i = 0; i < r.items.length; i++) {
      if (!_done.contains(i)) return i;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final section = AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 2);
    final r = _routine;
    return AuroraScaffold(
      title: t('Entrenamientos personalizados'),
      eyebrow: t('Academia vocal'),
      accent: AppColors.amber,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
        children: [
          if (r == null) ...[
            Text(
              t('Elegí cuánto tiempo tenés y qué querés mejorar. Cada ejercicio va en tu nivel, en tu tono y a tu velocidad.'),
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(t('DURACIÓN'), style: section),
            const SizedBox(height: 6),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final m in routineMinutes)
                  ChoiceChip(label: Text(t('{m} min', {'m': m})), selected: _minutes == m, onSelected: (_) => setState(() => _minutes = m)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(t('OBJETIVO'), style: section),
            const SizedBox(height: 6),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final f in RoutineFocus.values)
                  ChoiceChip(label: Text(t(f.label)), selected: _focus == f, onSelected: (_) => setState(() => _focus = f)),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            GradientButton(
              label: _building ? t('ARMANDO…') : t('ARMAR MI RUTINA'),
              icon: Icons.tune,
              onPressed: _building ? null : _build,
            ),
          ] else ...[
            Text(t('RUTINA DE {m} MIN · {f}', {'m': r.minutes, 'f': t(r.focus.label).toUpperCase()}), style: AppTypography.mono(size: 10, color: AppColors.amber, letterSpacing: 2)),
            const SizedBox(height: 4),
            Text(
              t('{n} ejercicios · unos {m} minutos. Podés pausar, saltear o terminar cuando quieras; si sentís molestias, pará.', {
                'n': r.items.length,
                'm': (r.secs / 60).round(),
              }),
              style: text.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            for (var i = 0; i < r.items.length; i++) ...[
              if (i == 0 || r.items[i - 1].block != r.items[i].block)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: 6),
                  child: Text('${_blockNumber(r, i)}. ${t(r.items[i].block).toUpperCase()}', style: section),
                ),
              _ItemRow(item: r.items[i], done: _done.contains(i), current: _nextIndex == i, onTap: () => _run(i)),
            ],
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: 6),
              child: Text('7. ${t('REVISIÓN DEL PROGRESO')}', style: section),
            ),
            if (_nextIndex == null || _done.isNotEmpty)
              _Review(since: _startedAt, done: _done.length, total: r.items.length),
            const SizedBox(height: AppSpacing.md),
            if (_nextIndex case final n?)
              GradientButton(
                label: _done.isEmpty ? t('EMPEZAR RUTINA') : t('SIGUIENTE: {x}', {'x': t(r.items[n].exercise.title).toUpperCase()}),
                icon: Icons.play_arrow_rounded,
                onPressed: () => _run(n),
              )
            else
              GradientButton(
                label: t('VER MI PROGRESO'),
                icon: Icons.insights,
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AcademyStatsScreen())),
              ),
            const SizedBox(height: AppSpacing.sm),
            if (_nextIndex != null && _done.isNotEmpty)
              TextButton(onPressed: () => setState(() => _done.add(_nextIndex!)), child: Text(t('Saltear este ejercicio'))),
            TextButton(
              onPressed: () => setState(() {
                _routine = null;
                _startedAt = null;
              }),
              child: Text(_done.isEmpty ? t('Cambiar duración u objetivo') : t('Terminar la rutina')),
            ),
          ],
        ],
      ),
    );
  }

  int _blockNumber(Routine r, int i) {
    const order = ['Preparación corporal', 'Calentamiento', 'Respiración', 'Afinación', 'Técnica principal', 'Aplicación musical'];
    return order.indexOf(r.items[i].block) + 1;
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.done, required this.current, required this.onTap});
  final RoutineItem item;
  final bool done;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tech = item.tech;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: PremiumCard(
        accent: current ? AppColors.amber : tech.color,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        child: Row(
          children: [
            Opacity(opacity: done ? 0.45 : 1, child: TechBadge(tech.id, color: tech.color, size: 36, glow: current)),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t(item.exercise.title), style: text.titleSmall),
                  Text(
                    '${t(tech.name)} · ${t(levelNames[item.level])} · ${item.sung == null ? t('guiado') : t('con micrófono')} · ~${(item.secs / 60).ceil()} min',
                    style: text.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(done ? Icons.check_circle : Icons.play_arrow_rounded, color: done ? AppColors.success : AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// Resumen de lo hecho en esta rutina (solo resultados medidos).
class _Review extends StatelessWidget {
  const _Review({required this.since, required this.done, required this.total});
  final DateTime? since;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return FutureBuilder<List<PracticeEntry>>(
      future: AcademyLog.load(),
      builder: (context, snap) {
        final from = since;
        final entries = [
          for (final e in snap.data ?? const <PracticeEntry>[])
            if (from != null && !e.at.isBefore(from)) e,
        ];
        final scored = [for (final e in entries) if (e.score != null) e.score!];
        final mins = (entries.fold(0, (a, e) => a + e.secs) / 60).round();
        return PremiumCard(
          accent: AppColors.amber,
          child: Text(
            scored.isEmpty
                ? t('Hiciste {d} de {n} ejercicios ({m} min). Todavía no hay resultados medidos en esta rutina.', {'d': done, 'n': total, 'm': mins})
                : t('Hiciste {d} de {n} ejercicios ({m} min). Promedio medido: {p}%. Mejor resultado: {b}%.', {
                    'd': done,
                    'n': total,
                    'm': mins,
                    'p': (scored.reduce((a, b) => a + b) / scored.length).round(),
                    'b': scored.reduce((a, b) => a > b ? a : b),
                  }),
            style: text.bodyMedium,
          ),
        );
      },
    );
  }
}
