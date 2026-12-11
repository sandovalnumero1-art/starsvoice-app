import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import '../l10n/l10n.dart';
import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

/// Lo que sumo una nota del karaoke con notas.
class NoteScore {
  const NoteScore({required this.grade, required this.points, this.phraseBonus = 0, this.multiplierUp = false});

  /// null si la nota no se podia detectar (no suma ni resta) y solo cerro
  /// una frase perfecta.
  final NoteGrade? grade;
  final int points;
  final int phraseBonus;
  final bool multiplierUp;
}

/// Reglas de puntaje del karaoke con notas (tipo SingStar):
///
/// * Afinacion (mediana de lo cantado en la nota, en cents):
///   PERFECTO <= 20 cents con la mitad de la nota bien pegada al tono,
///   GENIAL <= 35 cents (o la mitad de la nota a menos de 50 cents),
///   BIEN <= 70 cents, FUERA si cantaste pero lejos, SIN VOZ si no se oyo.
/// * Base: 100 / 80 / 50 / 10 / 0, por lo sostenido (llegar al 75% de la
///   nota da el 100%, sin cantar nada el 50%) y por el ritmo (entrar a
///   tiempo da el 100%, 450 ms tarde el 75%).
/// * Racha: PERFECTO y GENIAL la suben, BIEN la mantiene, FUERA y SIN VOZ la
///   cortan. Multiplicador x2 desde 3 seguidas, x3 desde 6, x4 desde 10.
/// * Frase perfecta (todas sus notas PERFECTO o GENIAL, 2 o mas): +50 por
///   nota de la frase.
/// * Las notas demasiado cortas para detectarlas (o silencios de la
///   melodia) no se castigan: si no se oyeron, no cuentan.
class KaraokeScoring {
  KaraokeScoring({required List<double> starts, required List<double> durations, List<String> lyrics = const []}) {
    var count = 0;
    var phrase = 0;
    for (var i = 0; i < starts.length; i++) {
      _phraseOf.add(phrase);
      count++;
      final last = i == starts.length - 1;
      final gap = last ? 0.0 : starts[i + 1] - (starts[i] + durations[i]);
      final text = i < lyrics.length ? lyrics[i].trim() : '';
      final ends = last || gap >= phraseGap || _punct.hasMatch(text) || count >= maxPhraseNotes;
      _phraseEnd.add(ends);
      if (ends) {
        phrase++;
        count = 0;
      }
    }
    phraseCount = math.max(1, phrase);
  }

  static const phraseGap = 0.35;
  static const maxPhraseNotes = 8;
  static const phraseBonusPerNote = 50;
  static final _punct = RegExp(r'[.,;:!?…]$');

  final _phraseOf = <int>[];
  final _phraseEnd = <bool>[];
  late final int phraseCount;

  int points = 0;
  int combo = 0;
  int bestCombo = 0;
  int perfectPhrases = 0;

  /// Calificacion de cada nota juzgada, en orden.
  final grades = <NoteGrade>[];
  int _phraseNotes = 0;
  bool _phraseClean = true;

  /// Frase (desde 0) a la que pertenece la nota [index].
  int phraseOf(int index) => _phraseOf.isEmpty ? 0 : _phraseOf[index.clamp(0, _phraseOf.length - 1)];

  int get multiplier => multiplierFor(combo);

  static int multiplierFor(int combo) => combo >= 10
      ? 4
      : combo >= 6
      ? 3
      : combo >= 3
      ? 2
      : 1;

  static NoteGrade gradeFor({required double? centsOff, double hitTight = 0, double hitLoose = 0}) {
    if (centsOff == null) return NoteGrade.miss;
    final c = centsOff.abs();
    if (c <= 20 && hitTight >= 0.5) return NoteGrade.perfect;
    if (c <= 35 || hitLoose >= 0.5) return NoteGrade.great;
    if (c <= 70) return NoteGrade.good;
    return NoteGrade.off;
  }

  static int basePoints(NoteGrade grade) => switch (grade) {
    NoteGrade.perfect => 100,
    NoteGrade.great => 80,
    NoteGrade.good => 50,
    NoteGrade.off => 10,
    NoteGrade.miss => 0,
  };

  static double sustainFactor(double coverage) => 0.5 + 0.5 * (coverage / 0.75).clamp(0.0, 1.0);

  static double rhythmFactor(double? timingMs) {
    if (timingMs == null) return 1;
    final ms = timingMs.abs();
    if (ms <= 120) return 1;
    return 1 - 0.25 * ((ms - 120) / 330).clamp(0.0, 1.0);
  }

  /// Juzga la nota [index] (en orden). Devuelve null si la nota no se podia
  /// detectar, no se canto y no cerro ninguna frase perfecta.
  NoteScore? add(
    int index, {
    required double? centsOff,
    double hitTight = 0,
    double hitLoose = 0,
    double coverage = 1,
    double? timingMs,
    bool scorable = true,
  }) {
    NoteGrade? grade;
    var pts = 0;
    var up = false;
    if (centsOff != null || scorable) {
      final g = gradeFor(centsOff: centsOff, hitTight: hitTight, hitLoose: hitLoose);
      grade = g;
      final before = multiplier;
      if (g.isHit) {
        combo++;
      } else if (g != NoteGrade.good) {
        combo = 0;
      }
      bestCombo = math.max(bestCombo, combo);
      up = multiplier > before;
      pts = (basePoints(g) * sustainFactor(coverage) * rhythmFactor(timingMs)).round() * multiplier;
      points += pts;
      grades.add(g);
      _phraseNotes++;
      if (!g.isHit) _phraseClean = false;
    }
    var bonus = 0;
    if (index < _phraseEnd.length && _phraseEnd[index]) {
      if (_phraseClean && _phraseNotes >= 2) {
        bonus = phraseBonusPerNote * _phraseNotes;
        points += bonus;
        perfectPhrases++;
      }
      _phraseNotes = 0;
      _phraseClean = true;
    }
    if (grade == null && bonus == 0) return null;
    return NoteScore(grade: grade, points: pts, phraseBonus: bonus, multiplierUp: up);
  }

  /// Precision ponderada de las notas juzgadas (0-100).
  double get accuracy {
    if (grades.isEmpty) return 0;
    double weight(NoteGrade g) => switch (g) {
      NoteGrade.perfect => 1,
      NoteGrade.great => 0.85,
      NoteGrade.good => 0.55,
      NoteGrade.off => 0.2,
      NoteGrade.miss => 0,
    };
    return 100 * grades.map(weight).reduce((a, b) => a + b) / grades.length;
  }

  static String rankFor(double accuracy) => accuracy >= 90
      ? 'S'
      : accuracy >= 78
      ? 'A'
      : accuracy >= 62
      ? 'B'
      : accuracy >= 45
      ? 'C'
      : 'D';

  static int starsFor(double accuracy) => accuracy >= 90
      ? 5
      : accuracy >= 78
      ? 4
      : accuracy >= 62
      ? 3
      : accuracy >= 45
      ? 2
      : accuracy >= 20
      ? 1
      : 0;

  SongPerformanceStats stats({int? previousBest}) => SongPerformanceStats(
    points: points,
    previousBest: previousBest,
    bestCombo: bestCombo,
    accuracy: accuracy,
    perfectPhrases: perfectPhrases,
    grades: List.unmodifiable(grades),
  );
}

/// Resumen de una cancion cantada con notas, para la pantalla de resultado.
class SongPerformanceStats {
  const SongPerformanceStats({
    required this.points,
    required this.bestCombo,
    required this.accuracy,
    required this.grades,
    this.perfectPhrases = 0,
    this.previousBest,
  });

  final int points;

  /// Mejor puntaje anterior en esta cancion (null si es la primera vez).
  final int? previousBest;
  final int bestCombo;
  final double accuracy;
  final int perfectPhrases;

  /// Calificacion de cada nota juzgada (paralela a los resultados).
  final List<NoteGrade> grades;

  int count(NoteGrade grade) => grades.where((g) => g == grade).length;
  String get rank => KaraokeScoring.rankFor(accuracy);
  int get stars => KaraokeScoring.starsFor(accuracy);
  bool get isNewBest => points > 0 && (previousBest == null || points > previousBest!);
}

/// Mensaje que motiva segun el rango.
String motivationFor(String rank) => switch (rank) {
  'S' => t('¡Sos una estrella! Afinación de otro nivel.'),
  'A' => t('¡Muy bien cantado! Estás a un paso de la perfección.'),
  'B' => t('Buen trabajo: seguí puliendo las notas largas.'),
  'C' => t('Vas por buen camino. Probá en un tono más cómodo.'),
  _ => t('Cada intento suma. ¡Volvé a intentarlo!'),
};

/// Resultado de un ejercicio o cancion: anillo con el puntaje que se
/// llena contando (o, en canciones con notas, rango + estrellas + puntos),
/// veredicto, XP ganada, barras por metrica que crecen en cascada y el
/// detalle nota por nota.
class ScoreResultView extends StatelessWidget {
  const ScoreResultView({
    super.key,
    required this.score,
    required this.xpEarned,
    this.showMelodic = false,
    this.insights = const [],
    this.stats,
    this.onNext,
    this.extra,
    this.onRetry,
  });

  /// Tarjeta extra debajo del desglose (p. ej. el analisis de la tecnica).
  final Widget? extra;

  /// Repetir el mismo ejercicio.
  final VoidCallback? onRetry;

  final ExerciseScore score;
  final int xpEarned;
  final bool showMelodic;
  final List<String> insights;
  final SongPerformanceStats? stats;

  /// Si hay un ejercicio siguiente (rutina), el boton principal lo abre.
  final VoidCallback? onNext;

  static String _verdict(double overall) {
    if (overall >= 90) return t('Excelente');
    if (overall >= 75) return t('Muy bien');
    if (overall >= 55) return t('Buen trabajo');
    return t('Segui practicando');
  }

  @override
  Widget build(BuildContext context) {
    final overall = score.overallScore.clamp(0, 100).toDouble();
    final stats = this.stats;
    final metrics = [
      (t('Afinacion'), score.pitchAccuracy),
      (t('Ritmo'), score.rhythmAccuracy),
      (t('Estabilidad'), score.stability),
      if (showMelodic) (t('Precision melodica'), score.melodicPrecision),
    ];
    final sectionStyle = AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 3);
    final grades = stats != null && stats.grades.length == score.noteResults.length ? stats.grades : null;
    return AuroraScaffold(
      title: t('Resultado'),
      accent: stats == null ? AppColors.aqua : rankColor(stats.rank),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xl),
        children: [
          if (stats != null)
            _SongHero(stats: stats, sectionStyle: sectionStyle)
          else
            FadeSlideIn(
              child: Center(
                child: RingProgress(
                  value: overall / 100,
                  size: 196,
                  strokeWidth: 12,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CountUpNumber(value: overall.round(), suffix: '%', style: AppTypography.statNumber(size: 56)),
                      Text(t('PUNTAJE'), style: sectionStyle),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          FadeSlideIn(
            delay: const Duration(milliseconds: 120),
            child: Center(
              child: ShimmerText(
                _verdict(stats?.accuracy ?? overall),
                style: AppTypography.serifItalic(size: 30, color: AppColors.textPrimary),
                delay: const Duration(milliseconds: 900),
              ),
            ),
          ),
          if (stats != null) ...[
            const SizedBox(height: AppSpacing.xs),
            FadeSlideIn(
              delay: const Duration(milliseconds: 160),
              child: Text(
                motivationFor(stats.rank),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          FadeSlideIn(
            delay: const Duration(milliseconds: 200),
            child: Center(child: _XpBadge(xp: xpEarned)),
          ),
          if (stats != null) ...[
            const SizedBox(height: AppSpacing.lg),
            FadeSlideIn(
              delay: const Duration(milliseconds: 240),
              child: Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      value: stats.count(NoteGrade.perfect),
                      label: t('Perfectas'),
                      color: NoteGrade.perfect.color,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _StatTile(
                      value: stats.bestCombo,
                      prefix: 'x',
                      label: t('Mejor racha'),
                      color: AppColors.pink,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _StatTile(value: stats.perfectPhrases, label: t('Frases perfectas'), color: AppColors.aqua),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          FadeSlideIn(
            delay: const Duration(milliseconds: 280),
            child: PremiumCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('DESGLOSE'), style: sectionStyle),
                  const SizedBox(height: AppSpacing.md),
                  for (var i = 0; i < metrics.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.md),
                    _MetricBar(
                      label: metrics[i].$1,
                      value: metrics[i].$2,
                      delay: Duration(milliseconds: 450 + i * 140),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (score.noteResults.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            FadeSlideIn(
              delay: const Duration(milliseconds: 360),
              child: PremiumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('NOTA POR NOTA'), style: sectionStyle),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < score.noteResults.length; i++)
                          _NoteResultChip(result: score.noteResults[i], grade: grades?[i]),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (extra != null) ...[
            const SizedBox(height: AppSpacing.md),
            FadeSlideIn(delay: const Duration(milliseconds: 400), child: extra!),
          ],
          if (insights.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            FadeSlideIn(
              delay: const Duration(milliseconds: 420),
              child: PremiumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final insight in insights)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(Icons.insights, size: 16, color: AppColors.aqua),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(child: Text(t(insight), style: Theme.of(context).textTheme.bodyMedium)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          FadeSlideIn(
            delay: const Duration(milliseconds: 480),
            child: GradientButton(
              label: t(onNext == null ? 'LISTO' : 'SIGUIENTE EJERCICIO'),
              icon: onNext == null ? Icons.check : Icons.arrow_forward,
              onPressed: onNext ?? () => Navigator.of(context).popUntil((r) => r.isFirst),
            ),
          ),
          if (onRetry != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: Text(t('Repetir ejercicio'))),
            ),
          if (onNext != null)
            TextButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: Text(t('Terminar por hoy')),
            ),
        ],
      ),
    );
  }
}

/// Cabecera de una cancion con notas: medalla de rango con estrellas que
/// estallan, las 5 estrellas, los puntos contando y el record personal.
class _SongHero extends StatelessWidget {
  const _SongHero({required this.stats, required this.sectionStyle});
  final SongPerformanceStats stats;
  final TextStyle sectionStyle;

  @override
  Widget build(BuildContext context) {
    final color = rankColor(stats.rank);
    final previous = stats.previousBest;
    return Column(
      children: [
        SizedBox(
          height: 150,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              StarBurst(color: color, size: 260, delay: const Duration(milliseconds: 500)),
              RankBadge(rank: stats.rank, size: 124),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        StarRating(stars: stats.stars, size: 26, delay: const Duration(milliseconds: 600)),
        const SizedBox(height: AppSpacing.md),
        Text(t('PUNTOS'), style: sectionStyle),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: CountUpNumber(
            value: stats.points,
            delay: const Duration(milliseconds: 300),
            duration: const Duration(milliseconds: 1800),
            style: AppTypography.statNumber(size: 64, color: Colors.white).copyWith(
              shadows: [Shadow(color: color.withValues(alpha: 0.8), blurRadius: 24)],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        if (stats.isNewBest)
          FadeSlideIn(
            delay: const Duration(milliseconds: 1800),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                color: AppColors.warning.withValues(alpha: 0.14),
                border: Border.all(color: AppColors.warning.withValues(alpha: 0.6)),
              ),
              child: Text(
                t('¡NUEVO RÉCORD PERSONAL!'),
                textAlign: TextAlign.center,
                style: AppTypography.mono(size: 10.5, color: AppColors.warning, letterSpacing: 1.6),
              ),
            ),
          )
        else if (previous != null)
          Text(
            t('Tu récord: {n}', {'n': previous}),
            style: AppTypography.mono(size: 10.5, color: AppColors.textSecondary, letterSpacing: 1.2),
          ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label, required this.color, this.prefix = ''});
  final int value;
  final String label;
  final Color color;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (prefix.isNotEmpty) Text(prefix, style: AppTypography.statNumber(size: 20, color: color)),
                CountUpNumber(
                  value: value,
                  delay: const Duration(milliseconds: 700),
                  duration: const Duration(milliseconds: 900),
                  style: AppTypography.statNumber(size: 28, color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.mono(size: 9, color: AppColors.textSecondary, letterSpacing: 0.8),
          ),
        ],
      ),
    );
  }
}

class _XpBadge extends StatelessWidget {
  const _XpBadge({required this.xp});
  final int xp;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        gradient: LinearGradient(
          colors: [AppColors.violet.withValues(alpha: 0.25), AppColors.aqua.withValues(alpha: 0.18)],
        ),
        border: Border.all(color: AppColors.aqua.withValues(alpha: 0.45)),
        boxShadow: [BoxShadow(color: AppColors.aqua.withValues(alpha: 0.2), blurRadius: 18)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.trending_up, size: 16, color: AppColors.aqua),
          const SizedBox(width: 6),
          Text('+', style: AppTypography.mono(size: 12, color: Colors.white)),
          CountUpNumber(
            value: xp,
            suffix: ' XP',
            delay: const Duration(milliseconds: 500),
            style: AppTypography.mono(size: 12, color: Colors.white, letterSpacing: 1.6),
          ),
        ],
      ),
    );
  }
}

class _MetricBar extends StatelessWidget {
  const _MetricBar({required this.label, required this.value, required this.delay});

  final String label;
  final double value;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final v = (value / 100).clamp(0.0, 1.0);
    final color = v >= 0.8 ? AppColors.aqua : (v >= 0.55 ? AppColors.blue : AppColors.violet);
    final total = 1100 + delay.inMilliseconds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            Text('${value.round()}%', style: AppTypography.mono(size: 12, color: color)),
          ],
        ),
        const SizedBox(height: 6),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: v),
          duration: Duration(milliseconds: total),
          curve: Interval(delay.inMilliseconds / total, 1, curve: AppMotion.expoOut),
          builder: (context, t, _) => Container(
            height: 8,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(4),
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: t,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  gradient: LinearGradient(colors: [AppColors.violet, color]),
                  boxShadow: [BoxShadow(color: color.withValues(alpha: 0.45), blurRadius: 10)],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NoteResultChip extends StatelessWidget {
  const _NoteResultChip({required this.result, this.grade});
  final NoteAttemptResult result;
  final NoteGrade? grade;

  @override
  Widget build(BuildContext context) {
    final color =
        grade?.color ??
        switch (result.judgement) {
          NoteJudgement.correct => AppColors.success,
          NoteJudgement.sharp => AppColors.sharp,
          NoteJudgement.flat => AppColors.flat,
          NoteJudgement.missed => AppColors.error,
        };
    final perfect = grade == NoteGrade.perfect;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: perfect ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.5)),
        boxShadow: perfect ? [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 8)] : null,
      ),
      child: Text(midiToNoteName(result.targetMidi), style: AppTypography.mono(size: 11, color: Colors.white)),
    );
  }
}
