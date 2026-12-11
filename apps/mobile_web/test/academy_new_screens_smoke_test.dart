import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/screens/academy_screen.dart';
import 'package:mobile_web/screens/academy_stats_screen.dart';
import 'package:mobile_web/screens/anatomy_lab_screen.dart';
import 'package:mobile_web/screens/ear_training_screen.dart';
import 'package:mobile_web/screens/guided_practice_screen.dart';
import 'package:mobile_web/screens/routine_screen.dart';
import 'package:mobile_web/screens/teacher_screen.dart';
import 'package:mobile_web/services/academy_catalog.dart';
import 'package:mobile_web/services/academy_log.dart';
import 'package:mobile_web/services/app_repositories.dart';
import 'package:mobile_web/services/demo/demo_auth_service.dart';
import 'package:mobile_web/services/technique_academy.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final auth = DemoAuthService();
  final repos = AppRepositories.demo();

  Future<void> show(WidgetTester tester, Widget w) async {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: w));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> done(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('cada categoria se abre y lista sus tecnicas', (tester) async {
    for (final c in academyCategories.where((c) => c.tool == null && c.techIds.length > 1)) {
      await show(tester, AcademyCategoryScreen(cat: c, authService: auth, repositories: repos));
      expect(find.text(TechniqueAcademy.byId(c.techIds.first)!.name), findsWidgets, reason: c.id);
      expect(tester.takeException(), isNull, reason: c.id);
    }
  });

  testWidgets('practica guiada: empieza, avanza y se termina cuando quieras', (tester) async {
    final tech = TechniqueAcademy.byId('resp_costo')!;
    await show(tester, GuidedPracticeScreen(tech: tech, exercise: tech.levels[0].first));
    await tester.scrollUntilVisible(find.text('EMPEZAR'), 300);
    await tester.tap(find.text('EMPEZAR'));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Inspirá por la nariz, expandiendo costillas'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Terminar acá'), 300);
    await tester.tap(find.text('Terminar acá'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(find.text('Práctica completada'), -300);
    expect((await AcademyLog.load()).length, 0, reason: 'menos de 5 s no cuenta');
    expect(tester.takeException(), isNull);
    await done(tester);
  });

  testWidgets('entrenamiento auditivo: ronda de 10 preguntas', (tester) async {
    await show(tester, const EarTrainingScreen());
    await tester.scrollUntilVisible(find.text('EMPEZAR'), 300);
    await tester.tap(find.text('EMPEZAR'));
    await tester.pump(const Duration(seconds: 2));
    for (var q = 0; q < 10; q++) {
      expect(find.text('PREGUNTA ${q + 1} DE 10'), findsOneWidget);
      await tester.tap(find.text('Segunda mayor'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.ensureVisible(find.textContaining(q == 9 ? 'VER RESULTADO' : 'SIGUIENTE'));
      await tester.tap(find.textContaining(q == 9 ? 'VER RESULTADO' : 'SIGUIENTE'));
      await tester.pump(const Duration(seconds: 2));
    }
    expect(find.text('RESULTADO', skipOffstage: false), findsOneWidget);
    expect((await AcademyLog.load()).single.tech, 'oido_intervals');
    expect(tester.takeException(), isNull);
    await done(tester);
  });

  testWidgets('profesor responde y ofrece practicar', (tester) async {
    await show(tester, TeacherScreen(authService: auth, repositories: repos));
    await tester.tap(find.text('¿Cómo hago un melisma?'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Practicar Melismas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rutina: se arma y muestra los bloques', (tester) async {
    await show(tester, RoutineScreen(authService: auth, repositories: repos));
    await tester.scrollUntilVisible(find.text('ARMAR MI RUTINA'), 300);
    await tester.tap(find.text('ARMAR MI RUTINA'));
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.drag(find.byType(ListView), const Offset(0, 4000));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('RUTINA DE 20 MIN', skipOffstage: false), findsOneWidget);
    expect(find.text('1. PREPARACIÓN CORPORAL', skipOffstage: false), findsOneWidget);
    await tester.scrollUntilVisible(find.text('EMPEZAR RUTINA'), 400);
    expect(tester.takeException(), isNull);
  });

  testWidgets('progreso, laboratorio 3D y pantalla principal', (tester) async {
    await AcademyLog.add(PracticeEntry(at: DateTime.now(), tech: 'afinacion', secs: 60, score: 80, pitch: 82, rhythm: 70));
    await show(tester, const AcademyStatsScreen());
    expect(find.text('Principiante'), findsOneWidget);
    expect(find.text('Primera práctica'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await show(tester, const AnatomyLabScreen(animId: 'vowel_a'));
    expect(find.text('♫ Glissando · laringe'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await done(tester);

    await show(tester, AcademyScreen(authService: auth, repositories: repos));
    expect(find.text('CONTINUAR APRENDIENDO'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('31 · Progreso y estadísticas'), 400);
    expect(tester.takeException(), isNull);
  });
}
