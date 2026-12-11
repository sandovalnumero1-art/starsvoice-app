import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

import '../widgets/score_result_view.dart';

class SongResultScreen extends StatelessWidget {
  const SongResultScreen({super.key, required this.score, required this.xpEarned, this.stats});

  final ExerciseScore score;
  final int xpEarned;

  /// Puntos, racha, rango y record de la cancion (karaoke con notas).
  final SongPerformanceStats? stats;

  @override
  Widget build(BuildContext context) => ScoreResultView(
    score: score,
    xpEarned: xpEarned,
    showMelodic: true,
    insights: _buildInsights(),
    stats: stats,
  );

  List<String> _buildInsights() {
    final correctMidis = score.noteResults
        .where((r) => r.judgement == NoteJudgement.correct)
        .map((r) => r.targetMidi)
        .toList();
    final hardMidis = score.noteResults
        .where((r) => r.judgement != NoteJudgement.correct)
        .map((r) => r.targetMidi)
        .toList();

    final insights = <String>[];
    if (correctMidis.isNotEmpty) {
      final low = correctMidis.reduce((a, b) => a < b ? a : b);
      final high = correctMidis.reduce((a, b) => a > b ? a : b);
      insights.add(t('Tus mejores notas estuvieron entre {a} y {b}.', {'a': midiToNoteName(low), 'b': midiToNoteName(high)}));
    }
    if (hardMidis.isNotEmpty) {
      final threshold = hardMidis.reduce((a, b) => a < b ? a : b);
      insights.add(t('Tuviste mas dificultad en las notas superiores a {n}.', {'n': midiToNoteName(threshold)}));
    }
    return insights;
  }
}
