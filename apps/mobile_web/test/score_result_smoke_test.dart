import 'package:audio_engine/audio_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/screens/song_result_screen.dart';

void main() {
  testWidgets('resultado muestra puntaje, desglose y notas sin desbordes', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final engine = PitchExerciseEngine();
    final results = [
      engine.judgeNote(targetMidi: 60, detectedHz: 261.6, timingOffsetMs: 300),
      engine.judgeNote(targetMidi: 62, detectedHz: 300, timingOffsetMs: 500),
      engine.judgeNote(targetMidi: 64, detectedHz: null, timingOffsetMs: 3000),
    ];
    await tester.pumpWidget(MaterialApp(home: SongResultScreen(score: engine.score(results), xpEarned: 40)));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('DESGLOSE'), findsOneWidget);
    expect(find.text('NOTA POR NOTA'), findsOneWidget);
  });
}
