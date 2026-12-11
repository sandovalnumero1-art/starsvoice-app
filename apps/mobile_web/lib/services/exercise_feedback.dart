import 'package:audio_engine/audio_engine.dart';

/// Consejos concretos a partir de como salio el ejercicio: hacia donde se
/// desafina, si cuestan mas los agudos o los graves, ritmo y estabilidad.
/// Textos base en espanol (se traducen al mostrarlos con t()).
List<String> exerciseInsights(ExerciseScore score) {
  final results = score.noteResults;
  if (results.isEmpty) return const [];
  final out = <String>[];

  final flat = results.where((r) => r.judgement == NoteJudgement.flat).length;
  final sharp = results.where((r) => r.judgement == NoteJudgement.sharp).length;
  final missed = results.where((r) => r.judgement == NoteJudgement.missed).length;

  if (missed >= 2 && missed / results.length >= 0.3) {
    out.add('Varias notas no se escucharon: cantá más fuerte, cerca del micrófono y con una vocal abierta ("a").');
  }
  if (flat >= 2 && flat > sharp) {
    out.add('Tendés a quedarte por debajo de la nota (calado): pensá la nota un poco más arriba y apoyá más el aire.');
  } else if (sharp >= 2 && sharp > flat) {
    out.add('Tendés a pasarte de la nota: relajá la garganta y cantá con menos empuje.');
  }

  // Agudos vs graves: puntaje medio del tercio mas alto contra el mas bajo.
  final detected = results.where((r) => r.centsOff != null).toList()..sort((a, b) => a.targetMidi.compareTo(b.targetMidi));
  if (detected.length >= 4 && detected.last.targetMidi - detected.first.targetMidi >= 5) {
    final k = detected.length ~/ 3;
    double err(Iterable<NoteAttemptResult> rs) => rs.map((r) => r.centsOff!.abs()).reduce((a, b) => a + b) / rs.length;
    final low = err(detected.take(k));
    final high = err(detected.skip(detected.length - k));
    if (high > low + 20 && high > 35) {
      out.add('Las notas agudas te cuestan más: probá con menos volumen y la voz más liviana, sin empujar.');
    } else if (low > high + 20 && low > 35) {
      out.add('Las notas graves salen menos claras: relajá la garganta y dejá que suenen en el pecho.');
    }
  }

  if (score.rhythmAccuracy < 60 && results.any((r) => r.timingOffsetMs != null)) {
    out.add('Entrás tarde: empezá a cantar apenas termina de sonar el piano.');
  }
  if (score.stability < 60 && detected.length >= 3) {
    out.add('La afinación se mueve de nota en nota: sostené cada una firme antes de cambiar.');
  }
  if (out.isEmpty && score.overallScore >= 90) {
    out.add('Impecable. Probá el mismo ejercicio un tono más arriba o uno de nivel más alto.');
  } else if (out.isEmpty && score.overallScore >= 70) {
    out.add('Vas bien: repetilo una vez más buscando que todas las notas queden verdes.');
  }
  return out.take(3).toList();
}
