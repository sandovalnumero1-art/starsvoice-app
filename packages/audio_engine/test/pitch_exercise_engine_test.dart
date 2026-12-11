import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import 'package:test/test.dart';

double midiToHz(int midi) => 440 * math.pow(2, (midi - 69) / 12).toDouble();

void main() {
  final engine = PitchExerciseEngine();

  group('judgeNote', () {
    test('nota exacta es correcta', () {
      final result = engine.judgeNote(targetMidi: 60, detectedHz: midiToHz(60));
      expect(result.judgement, NoteJudgement.correct);
    });

    test('nota bastante mas aguda que el objetivo es sharp', () {
      final result = engine.judgeNote(targetMidi: 60, detectedHz: midiToHz(60) * 1.03);
      expect(result.judgement, NoteJudgement.sharp);
    });

    test('nota bastante mas grave que el objetivo es flat', () {
      final result = engine.judgeNote(targetMidi: 60, detectedHz: midiToHz(60) * 0.97);
      expect(result.judgement, NoteJudgement.flat);
    });

    test('sin deteccion es missed', () {
      final result = engine.judgeNote(targetMidi: 60, detectedHz: null);
      expect(result.judgement, NoteJudgement.missed);
    });

    test('nota muy lejana (otra nota) es missed', () {
      final result = engine.judgeNote(targetMidi: 60, detectedHz: midiToHz(67));
      expect(result.judgement, NoteJudgement.missed);
    });
  });

  group('score', () {
    test('patron DO-MI-SOL-MI-DO todo correcto da 100 en afinacion', () {
      final pattern = [60, 64, 67, 64, 60];
      final results = pattern.map((midi) => engine.judgeNote(targetMidi: midi, detectedHz: midiToHz(midi))).toList();

      final score = engine.score(results);
      expect(score.pitchAccuracy, 100);
      expect(score.overallScore, greaterThan(90));
    });

    test('ejemplo del spec: DO MI SOL(alto) MI DO(bajo) da puntaje intermedio', () {
      final results = [
        engine.judgeNote(targetMidi: 60, detectedHz: midiToHz(60)), // DO correcto
        engine.judgeNote(targetMidi: 64, detectedHz: midiToHz(64)), // MI correcto
        engine.judgeNote(targetMidi: 67, detectedHz: midiToHz(67) * 1.03), // SOL alto
        engine.judgeNote(targetMidi: 64, detectedHz: midiToHz(64)), // MI correcto
        engine.judgeNote(targetMidi: 60, detectedHz: midiToHz(60) * 0.97), // DO bajo
      ];

      expect(results[0].judgement, NoteJudgement.correct);
      expect(results[2].judgement, NoteJudgement.sharp);
      expect(results[4].judgement, NoteJudgement.flat);

      final score = engine.score(results);
      expect(score.pitchAccuracy, greaterThan(60));
      expect(score.pitchAccuracy, lessThan(100));
    });

    test('lista vacia da todo cero sin lanzar excepcion', () {
      final score = engine.score([]);
      expect(score.overallScore, 0);
    });
  });

  group('ExercisePattern', () {
    test('fromJson parsea notes y note_duration_ms', () {
      final pattern = ExercisePattern.fromJson({
        'notes': [60, 64, 67, 64, 60],
        'note_duration_ms': 1500,
      });
      expect(pattern.notes, [60, 64, 67, 64, 60]);
      expect(pattern.noteDuration, const Duration(milliseconds: 1500));
    });

    test('fromJson usa 2000ms por defecto si no viene note_duration_ms', () {
      final pattern = ExercisePattern.fromJson({
        'notes': [60],
      });
      expect(pattern.noteDuration, const Duration(milliseconds: 2000));
    });
  });
}
