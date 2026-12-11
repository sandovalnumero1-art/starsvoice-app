import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/screens/register_test_screen.dart';

void main() {
  testWidgets('la prueba de passaggio explica los dos pasos antes de empezar', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RegisterTestScreen()));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1 · La sirena'), findsOneWidget);
    expect(find.text('2 · Tu zona cómoda'), findsOneWidget);
    expect(find.text('EMPEZAR LA SIRENA'), findsOneWidget);
  });
}
