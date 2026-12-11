import 'package:audio_engine/audio_engine.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/screens/mic_check_screen.dart';
import 'package:mobile_web/services/app_repositories.dart';
import 'package:mobile_web/services/demo/demo_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePermission implements MicrophonePermission {
  _FakePermission(this.state);
  MicPermissionState state;
  @override
  Future<MicPermissionState> check() async => state;
  @override
  Future<MicPermissionState> request() async => state = MicPermissionState.granted;
  @override
  Future<void> openAppSettings() async {}
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> show(WidgetTester tester, MicPermissionState s) async {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MicCheckScreen(
          permission: _FakePermission(s),
          authService: DemoAuthService(),
          repositories: AppRepositories.demo(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
  }

  Future<void> done(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  }

  testWidgets('sin permiso: pide el microfono y al permitir muestra los dos botones', (tester) async {
    await show(tester, MicPermissionState.denied);
    expect(find.text('FALTA EL PERMISO'), findsOneWidget);
    await tester.ensureVisible(find.byType(GradientButton));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byType(GradientButton));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('MICRÓFONO LISTO'), findsOneWidget);
    expect(find.text('COMENZAR ANÁLISIS DE VOZ'), findsOneWidget);
    expect(find.text('Probar afinación en vivo'), findsOneWidget);
    await done(tester);
  });

  testWidgets('con permiso: listo para escucharte', (tester) async {
    await show(tester, MicPermissionState.granted);
    expect(find.text('Todo listo para escucharte'), findsOneWidget);
    expect(find.text('COMENZAR ANÁLISIS DE VOZ'), findsOneWidget);
    await done(tester);
  });

  testWidgets('bloqueado: explica como habilitarlo', (tester) async {
    await show(tester, MicPermissionState.permanentlyDenied);
    expect(find.text('ABRIR CONFIGURACIÓN'), findsOneWidget);
    await done(tester);
  });
}
