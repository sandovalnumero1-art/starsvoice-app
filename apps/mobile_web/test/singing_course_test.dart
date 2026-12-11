import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/screens/course_screen.dart';
import 'package:mobile_web/services/academy_log.dart';
import 'package:mobile_web/services/app_repositories.dart';
import 'package:mobile_web/services/demo/demo_auth_service.dart';
import 'package:mobile_web/services/singing_course.dart';
import 'package:mobile_web/services/technique_academy.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('8 modulos y 40 lecciones completas y bien conectadas', () {
    expect(singingCourse.length, 8);
    final all = CourseProgress.allLessons;
    expect(all.length, 40);
    expect(all.map((l) => l.id).toSet().length, 40);
    for (final l in all) {
      expect(l.theory, isNotEmpty, reason: l.id);
      expect(l.keys.length, greaterThanOrEqualTo(2), reason: l.id);
      expect(l.mistakes, isNotEmpty, reason: l.id);
      expect(l.quiz.options.length, greaterThanOrEqualTo(3), reason: l.id);
      expect(l.quiz.correct, inInclusiveRange(0, l.quiz.options.length - 1), reason: l.id);
      expect(l.practice.isNotEmpty || l.ear, isTrue, reason: l.id);
      for (final id in l.practice) {
        expect(TechniqueAcademy.byId(id), isNotNull, reason: '${l.id} -> $id');
      }
    }
  });

  test('las lecciones se abren en orden', () {
    final all = CourseProgress.allLessons;
    expect(CourseProgress.unlocked(all[0], {}), isTrue);
    expect(CourseProgress.unlocked(all[1], {}), isFalse);
    expect(CourseProgress.unlocked(all[1], {all[0].id}), isTrue);
    expect(CourseProgress.next({all[0].id})!.id, all[1].id);
  });

  Future<void> show(WidgetTester tester, Widget w) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: w));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('leccion: hay que practicar y responder bien para completarla', (tester) async {
    final first = CourseProgress.allLessons.first;
    await show(tester, LessonScreen(lesson: first, authService: DemoAuthService(), repositories: AppRepositories.demo()));
    expect(find.text('1 · APRENDÉ'), findsOneWidget);
    // Respuesta incorrecta.
    await tester.tap(find.text(first.quiz.options[(first.quiz.correct + 1) % first.quiz.options.length]));
    await tester.pump();
    expect(find.text('No es esa. Volvé a leer "Lo clave" y probá otra vez.'), findsOneWidget);
    // Correcta, pero sin practicar.
    await tester.tap(find.text(first.quiz.options[first.quiz.correct]));
    await tester.pump();
    expect(find.text('Te falta practicar un ejercicio de esta lección.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leccion practicada y respondida: se completa y abre la siguiente', (tester) async {
    final all = CourseProgress.allLessons;
    await AcademyLog.add(PracticeEntry(at: DateTime.now(), tech: all.first.practice.first, secs: 60, score: 80));
    await show(tester, LessonScreen(lesson: all.first, authService: DemoAuthService(), repositories: AppRepositories.demo()));
    await tester.tap(find.text(all.first.quiz.options[all.first.quiz.correct]));
    await tester.pump();
    await tester.tap(find.text('COMPLETAR Y SEGUIR'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect((await CourseProgress.load()).contains(all.first.id), isTrue);
    expect(find.text(all[1].quiz.question), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('camino del curso', (tester) async {
    await show(tester, CourseScreen(authService: DemoAuthService(), repositories: AppRepositories.demo()));
    expect(find.text('EMPEZAR EL CURSO'), findsOneWidget);
    expect(find.text('MÓDULO 1 · 0/5'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
