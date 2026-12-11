import 'package:audio_engine/audio_engine.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/screens/song_result_screen.dart';
import 'package:mobile_web/widgets/score_result_view.dart';

void main() {
  test('calificacion por cents', () {
    expect(KaraokeScoring.gradeFor(centsOff: 8, hitTight: 0.8), NoteGrade.perfect);
    expect(KaraokeScoring.gradeFor(centsOff: 8, hitTight: 0.2), NoteGrade.great);
    expect(KaraokeScoring.gradeFor(centsOff: 30), NoteGrade.great);
    expect(KaraokeScoring.gradeFor(centsOff: -55), NoteGrade.good);
    expect(KaraokeScoring.gradeFor(centsOff: 120), NoteGrade.off);
    expect(KaraokeScoring.gradeFor(centsOff: null), NoteGrade.miss);
  });

  test('racha, multiplicador, frase perfecta y silencios sin castigo', () {
    // Dos frases: 4 notas, pausa larga, 2 notas.
    final scoring = KaraokeScoring(
      starts: [0, 1, 2, 3, 5, 6],
      durations: [1, 1, 1, 1, 1, 1],
      lyrics: ['la', 'la', 'la', 'la', 'na', 'na'],
    );
    expect(scoring.phraseCount, 2);
    final a = scoring.add(0, centsOff: 5, hitTight: 1)!;
    expect(a.points, 100);
    scoring.add(1, centsOff: 5, hitTight: 1);
    final third = scoring.add(2, centsOff: 5, hitTight: 1)!;
    expect(third.multiplierUp, isTrue);
    expect(third.points, 200);
    // Nota indetectable y sin voz: no cuenta ni corta la racha.
    final silent = scoring.add(3, centsOff: null, scorable: false);
    expect(silent, isNotNull); // cierra la frase perfecta
    expect(silent!.grade, isNull);
    expect(silent.phraseBonus, 3 * KaraokeScoring.phraseBonusPerNote);
    expect(scoring.combo, 3);
    // Fuera de tono: corta la racha.
    scoring.add(4, centsOff: 150);
    expect(scoring.combo, 0);
    expect(scoring.bestCombo, 3);
    scoring.add(5, centsOff: null);
    final stats = scoring.stats(previousBest: 10);
    expect(stats.isNewBest, isTrue);
    expect(stats.grades.length, 5);
    expect(stats.perfectPhrases, 1);
  });

  testWidgets('resultado de cancion con rango, estrellas y record sin desbordes', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final engine = PitchExerciseEngine();
    final results = [
      engine.judgeNote(targetMidi: 60, detectedHz: 261.6, timingOffsetMs: 30),
      engine.judgeNote(targetMidi: 62, detectedHz: 300, timingOffsetMs: 500),
    ];
    const stats = SongPerformanceStats(
      points: 12340,
      previousBest: 9000,
      bestCombo: 12,
      accuracy: 84,
      perfectPhrases: 2,
      grades: [NoteGrade.perfect, NoteGrade.off],
    );
    await tester.pumpWidget(
      MaterialApp(home: SongResultScreen(score: engine.score(results), xpEarned: 40, stats: stats)),
    );
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('A'), findsOneWidget);
    expect(find.text('12340'), findsOneWidget);
    expect(find.text('DESGLOSE'), findsOneWidget);
  });
}
