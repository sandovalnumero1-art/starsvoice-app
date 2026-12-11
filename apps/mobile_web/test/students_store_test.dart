import 'package:audio_engine/audio_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/students_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    StudentsStore.userId = null; // sin nube en tests
  });

  VoiceClassification classify(int low, int high) => classifyVoice(
    notes: [for (var m = low; m <= high; m++) SungNote(midi: m, accuracy: 80, stability: 80)],
  );

  test('alumnos: alta, pruebas acumuladas en orden y borrado', () async {
    final ana = await StudentsStore.add(name: '  Ana ', gender: 'female');
    expect(ana.name, 'Ana');
    expect(ana.isMale, false);

    var s = await StudentsStore.addRecord(ana, classify(57, 76), low: 57, high: 76, accuracy: 70, stability: 60);
    s = await StudentsStore.addRecord(s, classify(55, 79), low: 55, high: 79, accuracy: 82, stability: 70);

    final loaded = await StudentsStore.load();
    expect(loaded.length, 1);
    final r = loaded.single.records;
    expect(r.length, 2);
    expect(r.first.lowMidi, 57);
    expect(r.last.lowMidi, 55);
    expect(r.last.semitones, 24);
    expect(loaded.single.latest!.highMidi, 79);
    expect(r.last.family.name, isNotEmpty);

    await StudentsStore.remove(loaded.single);
    expect(await StudentsStore.load(), isEmpty);
  });

  test('alumnos: se listan por nombre y el sexo entra como pista', () async {
    await StudentsStore.add(name: 'Zoe');
    await StudentsStore.add(name: 'bruno', gender: 'male');
    final all = await StudentsStore.load();
    expect(all.map((s) => s.name).toList(), ['bruno', 'Zoe']);
    expect(all.first.isMale, true);
    expect(all.last.isMale, isNull);
  });
}
