import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/students_store.dart';
import '../services/voice_profile_store.dart';
import 'vocal_range_test_screen.dart';

/// Ficha de un alumno o amigo (Pro): su ultima voz y rango, cuanto cambio
/// desde la primera prueba y el historial completo. Desde aca se le hace
/// una prueba nueva.
class StudentDetailScreen extends StatefulWidget {
  const StudentDetailScreen({
    super.key,
    required this.student,
    required this.authService,
    required this.repositories,
  });

  final Student student;
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen> {
  late Student _student = widget.student;

  Future<void> _refresh() async {
    final all = await StudentsStore.load();
    final s = all.where((x) => x.id == _student.id).firstOrNull;
    if (s != null && mounted) setState(() => _student = s);
  }

  Future<void> _newTest() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VocalRangeTestScreen(
          authService: widget.authService,
          repositories: widget.repositories,
          student: _student,
        ),
      ),
    );
    await _refresh();
  }

  Future<void> _rename() async {
    final controller = TextEditingController(text: _student.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Cambiar nombre')),
        content: TextField(controller: controller, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(t('Cancelar'))),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(controller.text), child: Text(t('Guardar'))),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty) return;
    final updated = await StudentsStore.rename(_student, name);
    if (mounted) setState(() => _student = updated);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('¿Borrar a {name}?', {'name': _student.name})),
        content: Text(t('Se borran todas sus pruebas guardadas. No se puede deshacer.')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(t('Cancelar'))),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: Text(t('Borrar')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await StudentsStore.remove(_student);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = _student;
    final latest = s.latest;
    final first = s.records.isEmpty ? null : s.records.first;
    return AuroraScaffold(
      title: s.name,
      eyebrow: t('Mis cantantes'),
      accent: AppColors.amber,
      trailing: PopupMenuButton<String>(
        onSelected: (v) => v == 'rename' ? _rename() : _delete(),
        itemBuilder: (_) => [
          PopupMenuItem(value: 'rename', child: Text(t('Cambiar nombre'))),
          PopupMenuItem(value: 'delete', child: Text(t('Borrar'))),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
        children: [
          if (latest == null)
            FadeSlideIn(
              child: PremiumCard(
                elevated: true,
                accent: AppColors.amber,
                child: Text(
                  t('Todavía no tiene pruebas. Hacele la prueba de rango: canta las notas que le marca la app y queda guardado su tipo de voz y su rango.'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            )
          else ...[
            FadeSlideIn(child: _LatestCard(record: latest)),
            if (first != null && s.records.length > 1) ...[
              const SizedBox(height: AppSpacing.md),
              FadeSlideIn(
                delay: const Duration(milliseconds: 80),
                child: _ProgressCard(first: first, latest: latest, count: s.records.length),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            FadeSlideIn(
              delay: const Duration(milliseconds: 140),
              child: _HistoryCard(records: s.records.reversed.toList()),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          FadeSlideIn(
            delay: const Duration(milliseconds: 200),
            child: GradientButton(
              label: t(latest == null ? 'HACER LA PRUEBA' : 'NUEVA PRUEBA'),
              icon: Icons.mic,
              onPressed: _newTest,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            t('Pasale el celular: la prueba es igual que la tuya, pero el resultado va a la carpeta de {name}.', {
              'name': s.name,
            }),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

String _date(DateTime d) => '${d.day}/${d.month}/${d.year}';

class _LatestCard extends StatelessWidget {
  const _LatestCard({required this.record});
  final StudentRecord record;

  @override
  Widget build(BuildContext context) {
    final r = record;
    var start = r.lowMidi < 37 ? r.lowMidi - 1 : 36;
    var end = r.highMidi > 83 ? r.highMidi + 1 : 84;
    start -= start % 12;
    end += (12 - end % 12) % 12;
    return PremiumCard(
      elevated: true,
      accent: AppColors.amber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${t('ÚLTIMA PRUEBA')} · ${_date(r.date)}',
            style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary),
          ),
          const SizedBox(height: AppSpacing.sm),
          ShimmerText(t(r.subtype), style: Theme.of(context).textTheme.headlineMedium),
          Text(
            '${voiceTypeLabels[r.family]} · ${t('{p}% de confianza', {'p': (r.confidence * 100).round()})}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              _Extreme(label: t('MÁS GRAVE'), midi: r.lowMidi, color: AppColors.flat),
              Expanded(
                child: Column(
                  children: [
                    Text('${r.semitones}', style: AppTypography.statNumber(size: 24, color: Colors.white)),
                    Text(t('semitonos'), style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              _Extreme(label: t('MÁS AGUDA'), midi: r.highMidi, color: AppColors.sharp),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          PianoKeyboard(lowestMidi: r.lowMidi, highestMidi: r.highMidi, startMidi: start, endMidi: end, height: 96),
          if (r.accuracy != null) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(child: _Stat(label: t('AFINACIÓN'), value: r.accuracy!)),
                if (r.stability != null) ...[
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(child: _Stat(label: t('ESTABILIDAD'), value: r.stability!)),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Extreme extends StatelessWidget {
  const _Extreme({required this.label, required this.midi, required this.color});
  final String label;
  final int midi;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(label, style: AppTypography.mono(size: 9, color: AppColors.textTertiary)),
          const SizedBox(height: 4),
          Text(midiToNoteName(midi), style: AppTypography.statNumber(size: 24, color: color)),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary)),
        const SizedBox(height: 4),
        Text('${value.round()}%', style: AppTypography.statNumber(size: 22)),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Stack(
            children: [
              Container(height: 5, color: AppColors.outline),
              FractionallySizedBox(
                widthFactor: (value / 100).clamp(0.0, 1.0),
                child: Container(height: 5, decoration: const BoxDecoration(gradient: AppColors.gradientPrimary)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Primera prueba vs. ultima: notas ganadas abajo y arriba, semitonos
/// totales y afinacion.
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.first, required this.latest, required this.count});
  final StudentRecord first;
  final StudentRecord latest;
  final int count;

  @override
  Widget build(BuildContext context) {
    final lowGain = first.lowMidi - latest.lowMidi; // + = llega mas grave
    final highGain = latest.highMidi - first.highMidi; // + = llega mas agudo
    final rangeGain = latest.semitones - first.semitones;
    final accGain = (first.accuracy != null && latest.accuracy != null) ? latest.accuracy! - first.accuracy! : null;

    String delta(int n, String unit) => n == 0 ? t('igual') : '${n > 0 ? '+' : ''}$n $unit';
    Color tone(num n) => n > 0 ? AppColors.sharp : (n < 0 ? AppColors.flat : AppColors.textSecondary);

    final headline = rangeGain > 0
        ? t('Ganó {n} semitonos de rango desde la primera prueba.', {'n': rangeGain})
        : rangeGain < 0
        ? t('Hoy el rango salió {n} semitonos más corto que en la primera prueba: puede ser un mal día o cansancio.', {
            'n': -rangeGain,
          })
        : t('El rango se mantiene igual que en la primera prueba.');

    return PremiumCard(
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${t('PROGRESO')} · ${t('{n} pruebas', {'n': count})} · ${_date(first.date)} → ${_date(latest.date)}',
            style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(headline, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: AppSpacing.md),
          _ProgressRow(
            label: t('Nota más grave'),
            before: midiToNoteName(first.lowMidi),
            after: midiToNoteName(latest.lowMidi),
            delta: delta(lowGain, t('semitonos')),
            color: tone(lowGain),
          ),
          _ProgressRow(
            label: t('Nota más aguda'),
            before: midiToNoteName(first.highMidi),
            after: midiToNoteName(latest.highMidi),
            delta: delta(highGain, t('semitonos')),
            color: tone(highGain),
          ),
          _ProgressRow(
            label: t('Rango total'),
            before: '${first.semitones}',
            after: '${latest.semitones}',
            delta: delta(rangeGain, t('semitonos')),
            color: tone(rangeGain),
          ),
          if (accGain != null)
            _ProgressRow(
              label: t('Afinación'),
              before: '${first.accuracy!.round()}%',
              after: '${latest.accuracy!.round()}%',
              delta: delta(accGain.round(), t('puntos')),
              color: tone(accGain.round()),
            ),
          if (first.subtype != latest.subtype) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              t('El tipo de voz pasó de {a} a {b}: con más rango medido la clasificación se afina.', {
                'a': t(first.subtype),
                'b': t(latest.subtype),
              }),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({
    required this.label,
    required this.before,
    required this.after,
    required this.delta,
    required this.color,
  });
  final String label, before, after, delta;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
          Text('$before → $after', style: AppTypography.mono(size: 12, color: AppColors.textSecondary)),
          const SizedBox(width: AppSpacing.sm),
          SizedBox(
            width: 92,
            child: Text(
              delta,
              textAlign: TextAlign.end,
              style: AppTypography.mono(size: 11, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.records});

  /// De la mas nueva a la mas vieja.
  final List<StudentRecord> records;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.xs),
            child: Text(t('HISTORIAL'), style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary)),
          ),
          for (final r in records)
            ListTile(
              dense: true,
              leading: Text(_date(r.date), style: AppTypography.mono(size: 11, color: AppColors.textSecondary)),
              title: Text(t(r.subtype)),
              subtitle: Text(
                '${midiToNoteName(r.lowMidi)}–${midiToNoteName(r.highMidi)} · ${r.semitones} ${t('semitonos')}'
                '${r.accuracy != null ? ' · ${t('afinación')} ${r.accuracy!.round()}%' : ''}',
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ),
    );
  }
}
