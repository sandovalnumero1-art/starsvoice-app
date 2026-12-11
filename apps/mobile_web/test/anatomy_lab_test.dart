import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/screens/anatomy_lab_screen.dart';
import 'package:mobile_web/services/anatomy_3d.dart';
import 'package:mobile_web/services/anatomy_images.dart';
import 'package:mobile_web/services/anatomy_lab_data.dart';
import 'package:mobile_web/services/app_repositories.dart';
import 'package:mobile_web/services/demo/demo_auth_service.dart';
import 'package:mobile_web/services/technique_academy.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('las 9 ilustraciones vienen embebidas como WebP validos', () {
    expect(anatomyImageNames.length, 9);
    for (final n in anatomyImageNames) {
      final b = anatomyImage(n);
      expect(String.fromCharCodes(b.sublist(0, 4)), 'RIFF', reason: n);
      expect(String.fromCharCodes(b.sublist(8, 12)), 'WEBP', reason: n);
    }
    for (final f in LabFocus.values) {
      for (final i in f.images) {
        expect(anatomyImageNames, contains(i));
      }
    }
  });

  test('cada tecnica de la academia tiene su visualizacion en el laboratorio', () {
    for (final t in labTechs) {
      expect(TechniqueAcademy.byId(t.academyId), isNotNull, reason: t.key);
      expect(Anim3DRegistry.spec(Anim3DRegistry.forExercise(t.academyId, 0)), isNotNull);
    }
    for (final t in TechniqueAcademy.techniques) {
      expect(labTechs, contains(labTechFor(t.id)), reason: t.id);
    }
    expect(labTechFor('vibrato').key, 'vibrato');
    expect(labTechFor('vib_final').key, 'vibrato');
    expect(labTechFor('resp_costo').key, 'resp');
    expect(labTechFor('runs').key, 'melisma');
    expect(labTechFor('vocal_a').key, 'vocales');
    expect(labTechFor('falsete').key, 'mixta');
    expect(labTechFor('belting_inter').key, 'belting');
    for (final female in [false, true]) {
      for (final v in [LabView.front, LabView.side]) {
        for (final f in LabFocus.values) {
          final h = labHotspot(female, v, f);
          expect(f == LabFocus.all ? h == null : h != null, isTrue);
        }
      }
    }
    // El sonido de referencia sigue la tecnica.
    expect(labTechByKey('gliss').demo(1).midiAt(5.9), greaterThan(labTechByKey('gliss').demo(1).midiAt(0.1) + 10));
    expect(labTechByKey('staccato').demo(1).ampAt!(0.5), 0);
  });

  testWidgets('laboratorio: hombre/mujer, vistas, estructuras, zoom, reproduccion y 360°', (tester) async {
    tester.view.physicalSize = const Size(1080, 4200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: AnatomyLabScreen(techId: 'vib_final', authService: DemoAuthService(), repositories: AppRepositories.demo())),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('♫ Vibrato · laringe'), findsOneWidget);
    expect(find.text('Frontal · Cuerpo completo'), findsOneWidget);

    await tester.tap(find.text('Mujer'));
    await tester.tap(find.text('Lateral'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Lateral · Cuerpo completo'), findsOneWidget);

    await tester.tap(find.byTooltip('Ampliar'));
    await tester.tap(find.byTooltip('Restaurar'));
    await tester.tap(find.text('Laringe'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Laringe y fonación'), findsOneWidget);

    await tester.tap(find.text('360°'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('360° · esquema'), findsOneWidget);
    await tester.drag(find.byType(CustomPaint).first, const Offset(-120, 0));
    await tester.tap(find.text('Posterior'));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.scrollUntilVisible(find.byIcon(Icons.play_arrow_rounded), 200);
    await tester.pump();
    await tester.tap(find.byIcon(Icons.play_arrow_rounded).first);
    for (var i = 0; i < 45; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('0:02 / 0:06'), findsOneWidget);

    await tester.scrollUntilVisible(find.textContaining('EMPEZAR EJERCICIO DE VIBRATO'), 300);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
