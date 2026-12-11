import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/app_repositories.dart';
import 'package:mobile_web/services/demo/demo_auth_service.dart';
import 'package:mobile_web/services/pro_status.dart';
import 'package:mobile_web/services/routine_builder.dart';
import 'package:mobile_web/services/singing_course.dart';
import 'package:mobile_web/services/technique_progress_store.dart';
import 'package:mobile_web/services/training_plan.dart';
import 'package:mobile_web/widgets/training_plan_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _day(DateTime d) => DateTime(d.year, d.month, d.day).toIso8601String().substring(0, 10);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ProStatus.active.value = false;
  });

  test('30 dias con descansos, evaluacion final y personalizacion', () async {
    var days = await TrainingPlan.days();
    expect(days.length, TrainingPlan.proDays);
    expect([for (final d in days) if (d.rest) d.index], [6, 13, 20, 27]);
    expect(days.last.finalCheck, isTrue);

    // Lo que mas cuesta (vibrato) se refuerza una vez por semana.
    await TechniqueProgressStore.record('vibrato', 0, 40);
    await TechniqueProgressStore.record('afinacion', 0, 90);
    SharedPreferences.getInstance().then((p) => p.setString('fav_genres_v1', jsonEncode(['Soul'])));
    await Future<void>.delayed(Duration.zero);
    days = await TrainingPlan.days();
    for (final i in [2, 10, 17, 24]) {
      expect(days[i].focus, RoutineFocus.vibrato, reason: 'dia $i');
    }
    for (final i in [19, 25, 28]) {
      expect(days[i].focus, RoutineFocus.soul, reason: 'dia $i');
    }
  });

  test('estado: dia de hoy, minutos suficientes y dias hechos', () async {
    final s = await TrainingPlan.start(15);
    expect(s.todayIndex, 0);
    expect(TrainingPlan.enough(9, 15), isTrue);
    expect(TrainingPlan.enough(8, 15), isFalse);
    await TrainingPlan.markDone(0);
    expect((await TrainingPlan.load())!.done, {0});
    expect(TrainingPlan.daysFor(pro: false), 8);
    expect(TrainingPlan.daysFor(pro: true), 30);
  });

  test('las 40 lecciones se reparten en orden en los dias de entrenamiento', () async {
    final days = await TrainingPlan.days();
    final seen = <String>[];
    for (final d in days) {
      final l = TrainingPlan.lessonsFor(d.index, days);
      if (d.rest) expect(l, isEmpty);
      if (!d.rest) expect(l, isNotEmpty, reason: 'dia ${d.index}');
      seen.addAll(l.map((x) => x.id));
    }
    expect(seen, [for (final l in CourseProgress.allLessons) l.id]);
  });

  Future<void> show(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: TrainingPlanCard(authService: DemoAuthService(), repositories: AppRepositories.demo()),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('gratis: 8 dias abiertos y el resto bloqueado con PRO', (tester) async {
    await show(tester);
    expect(find.text('8 días gratis para empezar'), findsOneWidget);
    await tester.tap(find.text('EMPEZAR MI PLAN'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('0 de 8 días completados'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNWidgets(22));
    expect(find.text('Entrenamiento de 15 min'), findsOneWidget);
    expect(find.text('Lección del día'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.lock_outline).first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('DESBLOQUEAR CON PRO'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pro: los 30 dias abiertos', (tester) async {
    ProStatus.active.value = true;
    await show(tester);
    await tester.tap(find.text('EMPEZAR MI PLAN'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('0 de 30 días completados'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('gratis: despues del dia 8 sigue por su cuenta', (tester) async {
    final start = DateTime.now().subtract(const Duration(days: 9));
    SharedPreferences.setMockInitialValues({
      'training_plan_v1': jsonEncode({'s': _day(start), 'm': 20, 'd': [0, 1, 2, 3]}),
      // Dias 1-3 con su leccion hecha; el 4 solo entrenado (no cuenta completo).
      'singing_course_v1': jsonEncode([for (final l in CourseProgress.allLessons.take(4)) l.id]),
    });
    await show(tester);
    expect(find.text('Terminó tu plan gratuito de 8 días'), findsOneWidget);
    expect(find.text('3 de 8 días completados'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
