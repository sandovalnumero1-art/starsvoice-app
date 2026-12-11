import 'package:core_models/core_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/screens/academy_screen.dart';
import 'package:mobile_web/screens/similar_singers_screen.dart';
import 'package:mobile_web/services/app_repositories.dart';
import 'package:mobile_web/services/demo/demo_auth_service.dart';
import 'package:mobile_web/services/singer_references.dart';
import 'package:mobile_web/services/technique_academy.dart';
import 'package:mobile_web/services/voice_profile_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final auth = DemoAuthService();
  final repos = AppRepositories.demo();

  Future<void> show(WidgetTester tester, Widget w) async {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: w));
    await tester.pump(const Duration(seconds: 2));
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('academia: lista de tecnicas y entradas', (tester) async {
    await show(tester, AcademyScreen(authService: auth, repositories: repos));
    await tester.scrollUntilVisible(find.text('Cantantes con una voz similar a la tuya'), 300);
    await tester.scrollUntilVisible(find.text('10 · Vibrato'), 300);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cada tecnica se dibuja sin desbordes', (tester) async {
    for (final tech in TechniqueAcademy.techniques) {
      await show(tester, TechniqueScreen(tech: tech, authService: auth, repositories: repos));
      expect(find.text('CÓMO SE HACE'), findsOneWidget, reason: tech.id);
      expect(tester.takeException(), isNull, reason: tech.id);
    }
  });

  testWidgets('cantantes similares, ficha y combinar', (tester) async {
    await show(tester, SimilarSingersScreen(authService: auth, repositories: repos));
    expect(find.text('Elegí uno o más géneros para ver recomendaciones.'), findsOneWidget);
    await tester.tap(find.text('Soul'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Teddy Swims'), findsOneWidget);

    for (final s in singers) {
      await show(
        tester,
        SingerDetailScreen(
          singer: s,
          profile: const StoredVoiceProfile(
            subtype: 'Tenor lírico',
            family: VoiceType.tenor,
            confidence: 0.8,
            fromSinging: true,
            tessituraLow: 50,
            tessituraHigh: 69,
          ),
          authService: auth,
          repositories: repos,
        ),
      );
      await tester.scrollUntilVisible(find.text('APRENDER SU ESTILO VOCAL'), 400);
      expect(tester.takeException(), isNull, reason: s.name);
    }

    await show(tester, CombineSingersScreen(authService: auth, repositories: repos));
    await tester.tap(find.text('Teddy Swims'));
    await tester.tap(find.text('John Newman'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.scrollUntilVisible(find.text('Teddy Swims + John Newman'), 300);
    expect(find.text('CREAR MI RUTINA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
