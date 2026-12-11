import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/screens/speech_analysis_screen.dart';
import 'package:mobile_web/services/app_repositories.dart';
import 'package:mobile_web/services/demo/demo_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('elegir otra persona muestra su sexo y avisa que no toca tu perfil', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: SpeechAnalysisScreen(authService: DemoAuthService(), repositories: AppRepositories.demo())));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('¿DE QUIÉN ES LA VOZ?'), findsOneWidget);
    expect(find.text('Mujer'), findsNothing);
    await tester.tap(find.text('Otra persona'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Mujer'), findsOneWidget);
    expect(find.text('Su resultado no se guarda en tu perfil ni cambia tu tipo de voz.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
