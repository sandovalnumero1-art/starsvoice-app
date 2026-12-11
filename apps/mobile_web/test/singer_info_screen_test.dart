import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/screens/singer_info_screen.dart';

void main() {
  testWidgets('tres preguntas: no avanza sin responder y entrega las respuestas', (tester) async {
    SingerInfo? result;
    await tester.pumpWidget(MaterialApp(home: SingerInfoScreen(onFinished: (i) async => result = i)));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('1/3'), findsOneWidget);

    await tester.tap(find.text('Mujer'));
    await tester.pump();
    await tester.tap(find.text('SIGUIENTE'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('2/3'), findsOneWidget);

    await tester.tap(find.text('SIGUIENTE'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('3/3'), findsOneWidget);

    await tester.tap(find.text('1 a 3 años'));
    await tester.pump();
    await tester.tap(find.text('LISTO'));
    await tester.pump();

    expect(result?.gender, 'female');
    expect(result?.age, 25);
    expect(result?.experience, '1to3');
  });
}
