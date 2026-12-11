import 'dart:math' as math;

enum NoteJudgement { correct, sharp, flat, missed }

class NoteAttemptResult {
  const NoteAttemptResult({required this.targetMidi, required this.judgement, this.centsOff, this.timingOffsetMs});

  final int targetMidi;
  final NoteJudgement judgement;

  /// Desvio de afinacion respecto del objetivo, null si no se detecto nada.
  final double? centsOff;

  /// Desvio de tiempo respecto de cuando deberia haber empezado la nota,
  /// en milisegundos. Null si no se midio ritmo para este intento.
  final double? timingOffsetMs;
}

class ExerciseScore {
  const ExerciseScore({
    required this.noteResults,
    required this.pitchAccuracy,
    required this.rhythmAccuracy,
    required this.stability,
    required this.overallScore,
    required this.melodicPrecision,
  });

  final List<NoteAttemptResult> noteResults;
  final double pitchAccuracy;
  final double rhythmAccuracy;
  final double stability;
  final double overallScore;

  /// Fraccion (0-100) de notas juzgadas exactamente 'correct'. A
  /// diferencia de pitchAccuracy (graduada), es un hit-rate binario:
  /// util para canciones ("precision melodica").
  final double melodicPrecision;
}

/// Evalua intentos de canto contra un ExercisePattern: por cada nota
/// objetivo, juzga si el usuario la afino (correcta/sostenida/baja/no
/// detectada) y al final calcula los puntajes agregados del ejercicio.
class PitchExerciseEngine {
  PitchExerciseEngine({
    this.inTuneCentsThreshold = 25,
    this.closeCentsThreshold = 75,
    this.onTimeMsThreshold = 150,
    this.lateMsThreshold = 400,
  });

  final double inTuneCentsThreshold;
  final double closeCentsThreshold;
  final double onTimeMsThreshold;
  final double lateMsThreshold;

  /// Juzga un unico intento: [detectedHz] es la frecuencia detectada
  /// mientras se esperaba [targetMidi] (o null si no hubo deteccion clara).
  NoteAttemptResult judgeNote({required int targetMidi, double? detectedHz, double? timingOffsetMs}) {
    if (detectedHz == null) {
      return NoteAttemptResult(targetMidi: targetMidi, judgement: NoteJudgement.missed);
    }

    final targetHz = 440 * math.pow(2, (targetMidi - 69) / 12);
    final centsOff = 1200 * (math.log(detectedHz / targetHz) / math.ln2);

    final judgement = centsOff.abs() <= inTuneCentsThreshold
        ? NoteJudgement.correct
        : (centsOff.abs() > closeCentsThreshold
              ? NoteJudgement.missed
              : (centsOff > 0 ? NoteJudgement.sharp : NoteJudgement.flat));

    return NoteAttemptResult(
      targetMidi: targetMidi,
      judgement: judgement,
      centsOff: centsOff,
      timingOffsetMs: timingOffsetMs,
    );
  }

  ExerciseScore score(List<NoteAttemptResult> results) {
    if (results.isEmpty) {
      return const ExerciseScore(
        noteResults: [],
        pitchAccuracy: 0,
        rhythmAccuracy: 0,
        stability: 0,
        overallScore: 0,
        melodicPrecision: 0,
      );
    }

    final pitchScores = results.map(_pitchScoreFor).toList();
    final pitchAccuracy = _average(pitchScores);

    final timedResults = results.where((r) => r.timingOffsetMs != null).toList();
    final rhythmAccuracy = timedResults.isEmpty ? 100.0 : _average(timedResults.map(_rhythmScoreFor).toList());

    final detected = results.where((r) => r.centsOff != null).map((r) => r.centsOff!).toList();
    final stability = detected.length < 2 ? (detected.isEmpty ? 0.0 : 100.0) : _stabilityScore(detected);

    final overallScore = pitchAccuracy * 0.5 + rhythmAccuracy * 0.2 + stability * 0.3;
    final melodicPrecision = 100 * results.where((r) => r.judgement == NoteJudgement.correct).length / results.length;

    return ExerciseScore(
      noteResults: results,
      pitchAccuracy: pitchAccuracy,
      rhythmAccuracy: rhythmAccuracy,
      stability: stability,
      overallScore: overallScore,
      melodicPrecision: melodicPrecision,
    );
  }

  double _pitchScoreFor(NoteAttemptResult result) {
    switch (result.judgement) {
      case NoteJudgement.correct:
        return 100;
      case NoteJudgement.sharp:
      case NoteJudgement.flat:
        final cents = result.centsOff!.abs();
        final t = ((cents - inTuneCentsThreshold) / (closeCentsThreshold - inTuneCentsThreshold)).clamp(0, 1);
        return 100 - t * 60; // entre 40 y 100
      case NoteJudgement.missed:
        return 0;
    }
  }

  double _rhythmScoreFor(NoteAttemptResult result) {
    final offset = result.timingOffsetMs!.abs();
    if (offset <= onTimeMsThreshold) return 100;
    if (offset >= lateMsThreshold) return 0;
    final t = (offset - onTimeMsThreshold) / (lateMsThreshold - onTimeMsThreshold);
    return 100 * (1 - t);
  }

  double _stabilityScore(List<double> centsValues) {
    final mean = _average(centsValues);
    final variance = centsValues.map((c) => (c - mean) * (c - mean)).reduce((a, b) => a + b) / centsValues.length;
    final stdDev = math.sqrt(variance);
    return (100 - stdDev).clamp(0, 100);
  }

  double _average(List<double> values) => values.reduce((a, b) => a + b) / values.length;
}
