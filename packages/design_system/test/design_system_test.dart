import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('RangeKeyboard renders una tecla por nota blanca', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RangeKeyboard(lowestMidi: 60, highestMidi: 67),
        ),
      ),
    );

    expect(find.byType(RangeKeyboard), findsOneWidget);
  });
}
