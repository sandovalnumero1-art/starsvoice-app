import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_web/main.dart';

void main() {
  testWidgets('sin env configurado muestra el aviso de Supabase', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    // Primero se ve el splash; despues de su tiempo aparece la app.
    await tester.pump(const Duration(milliseconds: 8000));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.textContaining('No se pudo conectar con StarsVoice'), findsOneWidget);
  });
}
