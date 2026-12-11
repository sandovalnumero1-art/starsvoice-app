import 'package:audio_engine/audio_engine.dart';
import 'package:flutter/material.dart';

import '../widgets/score_result_view.dart';

class ExerciseResultScreen extends StatelessWidget {
  const ExerciseResultScreen({
    super.key,
    required this.score,
    required this.xpEarned,
    this.insights = const [],
    this.nextScreen,
    this.extra,
    this.retryScreen,
  });

  /// Tarjeta extra (analisis de la tecnica en la academia).
  final Widget? extra;

  /// Para repetir el mismo ejercicio.
  final WidgetBuilder? retryScreen;

  final ExerciseScore score;
  final int xpEarned;
  final List<String> insights;

  /// Siguiente ejercicio de la rutina, si hay.
  final WidgetBuilder? nextScreen;

  @override
  Widget build(BuildContext context) => ScoreResultView(
    score: score,
    xpEarned: xpEarned,
    insights: insights,
    extra: extra,
    onRetry: retryScreen == null
        ? null
        : () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: retryScreen!)),
    onNext: nextScreen == null
        ? null
        : () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: nextScreen!)),
  );
}
