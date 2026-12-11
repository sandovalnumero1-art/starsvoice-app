import 'dart:async';
import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/academy_log.dart';
import '../services/piano_player.dart';

const intervalNames = {
  1: 'Segunda menor',
  2: 'Segunda mayor',
  3: 'Tercera menor',
  4: 'Tercera mayor',
  5: 'Cuarta justa',
  6: 'Tritono',
  7: 'Quinta justa',
  8: 'Sexta menor',
  9: 'Sexta mayor',
  10: 'Séptima menor',
  11: 'Séptima mayor',
  12: 'Octava',
};

enum EarMode { direction, intervals, chords }

/// Entrenamiento auditivo: el piano toca y vos elegis la respuesta. 10
/// preguntas por ronda; el resultado se guarda en tu progreso.
class EarTrainingScreen extends StatefulWidget {
  const EarTrainingScreen({super.key});

  @override
  State<EarTrainingScreen> createState() => _EarTrainingScreenState();
}

class _EarTrainingScreenState extends State<EarTrainingScreen> {
  static const _rounds = 10;
  static const _levels = [
    [2, 4, 7, 12],
    [1, 2, 3, 4, 5, 7, 9, 12],
    [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
  ];
  static const _chords = <String, List<int>>{
    'Mayor': [0, 4, 7],
    'Menor': [0, 3, 7],
    'Disminuido': [0, 3, 6],
    'Aumentado': [0, 4, 8],
  };

  final _piano = PianoPlayer(voices: 4);
  final _rng = math.Random();
  EarMode _mode = EarMode.intervals;
  int _level = 0;
  bool _harmonic = false;
  int _q = 0;
  int _right = 0;
  int _root = 60;
  String _answer = '';
  String? _picked;
  DateTime? _started;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    PianoPlayer.preload([for (var m = 48; m <= 84; m++) m]);
  }

  @override
  void dispose() {
    _token++;
    _piano.dispose();
    super.dispose();
  }

  List<String> get _options => switch (_mode) {
    EarMode.direction => ['Sube', 'Baja', 'Igual'],
    EarMode.intervals => [for (final i in _levels[_level]) intervalNames[i]!],
    EarMode.chords => _level == 0 ? ['Mayor', 'Menor'] : _chords.keys.toList(),
  };

  void _start() {
    _started = DateTime.now();
    setState(() {
      _q = 0;
      _right = 0;
    });
    _next();
  }

  void _next() {
    _root = 55 + _rng.nextInt(11);
    setState(() {
      _picked = null;
      _answer = _options[_rng.nextInt(_options.length)];
    });
    _play();
  }

  List<int> get _notes {
    switch (_mode) {
      case EarMode.direction:
        final d = 1 + _rng.nextInt(_level == 0 ? 7 : 4);
        return switch (_answer) {
          'Sube' => [_root, _root + d],
          'Baja' => [_root, _root - d],
          _ => [_root, _root],
        };
      case EarMode.intervals:
        final i = intervalNames.entries.firstWhere((e) => e.value == _answer).key;
        return [_root, _root + i];
      case EarMode.chords:
        return [for (final s in _chords[_answer]!) _root + s];
    }
  }

  late List<int> _current = const [];

  Future<void> _play({bool replay = false}) async {
    final token = ++_token;
    if (!replay) _current = _notes;
    final notes = _current;
    final together = _harmonic && _mode != EarMode.direction;
    for (var i = 0; i < notes.length; i++) {
      if (token != _token || !mounted) return;
      unawaited(_piano.play(notes[i], volume: 0.9, stopAfter: const Duration(milliseconds: 1400)));
      if (!together) await Future.delayed(const Duration(milliseconds: 750));
    }
  }

  Future<void> _pick(String o) async {
    if (_picked != null) return;
    final ok = o == _answer;
    setState(() {
      _picked = o;
      if (ok) _right++;
    });
    if (_q + 1 >= _rounds) {
      final secs = DateTime.now().difference(_started!).inSeconds;
      final pct = (_right * 100 / _rounds).round();
      await AcademyLog.add(PracticeEntry(at: DateTime.now(), tech: 'oido_${_mode.name}', secs: secs, score: pct, pitch: pct));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final playing = _started != null && _q < _rounds;
    final finished = _started != null && _q >= _rounds;
    return AuroraScaffold(
      title: t('Entrenamiento auditivo'),
      eyebrow: t('Academia vocal'),
      accent: AppColors.aqua,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.xl),
        children: [
          if (!playing) ...[
            Text(
              t('Escuchá y respondé. Reconocer intervalos y acordes de oído hace que afines y aprendas melodías mucho más rápido.'),
              style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(t('QUÉ ENTRENAR'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 2)),
            const SizedBox(height: 6),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final (m, l) in [(EarMode.direction, '¿Sube o baja?'), (EarMode.intervals, 'Intervalos'), (EarMode.chords, 'Acordes')])
                  ChoiceChip(label: Text(t(l)), selected: _mode == m, onSelected: (_) => setState(() => _mode = m)),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(t('DIFICULTAD'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 2)),
            const SizedBox(height: 6),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (var l = 0; l < 3; l++)
                  ChoiceChip(label: Text(t(['Principiante', 'Intermedio', 'Avanzado'][l])), selected: _level == l, onSelected: (_) => setState(() => _level = l)),
              ],
            ),
            if (_mode != EarMode.direction)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _harmonic,
                onChanged: (v) => setState(() => _harmonic = v),
                title: Text(t('Notas juntas (armónico)')),
                subtitle: Text(t('Más difícil: las notas suenan a la vez.')),
              ),
            const SizedBox(height: AppSpacing.sm),
            Text(t('Opciones: {o}', {'o': _options.map(t).join(', ')}), style: text.bodySmall),
            const SizedBox(height: AppSpacing.lg),
            if (finished)
              PremiumCard(
                accent: AppColors.aqua,
                child: Column(
                  children: [
                    Text(t('RESULTADO'), style: AppTypography.mono(size: 10, color: AppColors.aqua, letterSpacing: 2)),
                    const SizedBox(height: 6),
                    Text('$_right / $_rounds', style: AppTypography.mono(size: 40, color: Colors.white)),
                    Text(
                      _right >= 9
                          ? t('¡Excelente oído! Probá la dificultad siguiente.')
                          : _right >= 6
                          ? t('Bien. Repetí esta dificultad hasta llegar a 9.')
                          : t('Seguí practicando: escuchá cada respuesta dos veces.'),
                      textAlign: TextAlign.center,
                      style: text.bodyMedium,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            GradientButton(label: finished ? t('OTRA RONDA') : t('EMPEZAR'), icon: Icons.play_arrow_rounded, onPressed: _start),
          ] else ...[
            Text(t('PREGUNTA {a} DE {b}', {'a': _q + 1, 'b': _rounds}), style: AppTypography.mono(size: 10, color: AppColors.aqua, letterSpacing: 2)),
            const SizedBox(height: AppSpacing.sm),
            Text(
              switch (_mode) {
                EarMode.direction => t('¿La segunda nota sube, baja o es igual?'),
                EarMode.intervals => t('¿Qué intervalo es?'),
                EarMode.chords => t('¿Qué acorde es?'),
              },
              style: text.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(onPressed: () => _play(replay: true), icon: const Icon(Icons.refresh), label: Text(t('Escuchar otra vez'))),
            const SizedBox(height: AppSpacing.md),
            for (final o in _options)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _Option(
                  label: t(o),
                  state: _picked == null ? 0 : (o == _answer ? 1 : (o == _picked ? -1 : 0)),
                  onTap: () => _pick(o),
                ),
              ),
            if (_picked != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _picked == _answer ? t('¡Correcto!') : t('Era: {x}', {'x': t(_answer)}),
                style: text.titleSmall?.copyWith(color: _picked == _answer ? AppColors.success : AppColors.warning),
              ),
              const SizedBox(height: AppSpacing.sm),
              GradientButton(
                label: _q + 1 >= _rounds ? t('VER RESULTADO') : t('SIGUIENTE'),
                icon: Icons.arrow_forward,
                onPressed: () {
                  setState(() => _q++);
                  if (_q < _rounds) _next();
                },
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.label, required this.state, required this.onTap});
  final String label;

  /// 1 correcta, -1 elegida y mal, 0 neutra.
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
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: c.withValues(alpha: 0.6)),
          ),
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
