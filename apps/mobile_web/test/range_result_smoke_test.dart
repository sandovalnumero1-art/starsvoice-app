import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/screens/vocal_range_result_screen.dart';

HarmonicProfile _timbre(double f0, List<double> amps) {
  final b = Float32List(2048);
  for (var i = 0; i < b.length; i++) {
    var v = 0.0;
    for (var k = 0; k < amps.length; k++) {
      v += amps[k] * math.sin(2 * math.pi * f0 * (k + 1) * i / 44100);
    }
    b[i] = v * 0.2;
  }
  return HarmonicAnalyzer().analyzeFrame(b, 44100, f0)!;
}

void main() {
  testWidgets('resultado muestra subtipo, mapa vocal, registros y afinacion', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final chest = [for (var k = 1; k <= 15; k++) 1 / math.pow(k, 0.8).toDouble()];
    final notes = [
      for (var m = 43; m <= 69; m++)
        SungNote(
          midi: m,
          accuracy: 85,
          stability: 82,
          timbre: _timbre(440 * math.pow(2, (m - 69) / 12).toDouble(), m >= 66 ? const [1.0, 0.15, 0.05] : chest),
        ),
    ];
    final classification = classifyVoice(speakingF0Hz: 110, notes: notes);

    final result = VocalRangeResult(
      id: 'r',
      userId: 'u',
      lowestNoteMidi: 43,
      highestNoteMidi: 69,
      testedAt: DateTime(2026, 1, 1),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: VocalRangeResultScreen(result: result, classification: classification, pitchAccuracy: 87, stability: 84),
      ),
    );
    await tester.pump(const Duration(seconds: 3));

    expect(find.textContaining('Barítono'), findsWidgets);
    expect(find.text('TU RANGO EN NÚMEROS'), findsOneWidget);
    expect(find.text('98 Hz'), findsOneWidget);
    expect(find.text('Tesitura cómoda sugerida'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('AFINACIÓN'), 300);
    expect(find.text('AFINACIÓN'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('TU MAPA VOCAL'), 300);
    expect(find.text('TU MAPA VOCAL'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Voz de pecho'), 300);
    expect(find.text('Tesitura cómoda'), findsOneWidget);
    expect(find.text('Voz de pecho'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // animaciones de lo que entro al scrollear
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('otra persona: dice que no se guardo y no usa tu historial', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final c = classifyVoice(isMale: false, speakingF0Hz: 210, notes: [
      for (var m = 55; m <= 79; m++) SungNote(midi: m, accuracy: 85, stability: 82),
    ]);
    final result = VocalRangeResult(id: 'student', userId: 'u', lowestNoteMidi: 55, highestNoteMidi: 79, testedAt: DateTime(2026, 1, 1));
    await tester.pumpWidget(MaterialApp(home: VocalRangeResultScreen(result: result, classification: c, guest: true)));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Su voz'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('no se guardó en tu perfil'), 300);
    expect(find.textContaining('no se guardó en tu perfil'), findsOneWidget);
    expect(find.textContaining('carpeta de'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
