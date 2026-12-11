import 'package:audio_engine/audio_engine.dart';
import 'package:test/test.dart';

/// Subtipos masculinos de la voz mas grave a la mas aguda.
const maleScale = [
  'Bajo profundo (basso profondo)',
  'Bajo dramático',
  'Bajo lírico',
  'Bajo cantante',
  'Bajo-barítono',
  'Barítono dramático',
  'Barítono lírico-spinto',
  'Barítono lírico',
  'Barítono ligero',
  'Barítono Martin',
  'Tenor dramático',
  'Tenor spinto',
  'Tenor lírico',
  'Tenor ligero (leggiero)',
  'Tenorino / tenor altino',
];

void main() {
  test('al subir la voz, el resultado avanza en orden por la escala (sin saltos)', () {
    var last = -1;
    final seen = <String>[];
    for (var lo = 37; lo <= 49; lo++) {
      final f0 = 85.0 * (1 + (lo - 37) * 0.04);
      final c = classifyVoice(
        speakingF0Hz: f0,
        isMale: true,
        notes: [for (var m = lo; m <= lo + 26; m++) SungNote(midi: m, accuracy: 85, stability: 80)],
      );
      final i = maleScale.indexOf(c.subtype);
      expect(i, isNot(-1), reason: c.subtype);
      seen.add('$lo:${c.subtype}');
      expect(i, greaterThanOrEqualTo(last), reason: seen.join(' | '));
      // Nunca salta mas de 3 escalones de una voz a la siguiente (medio tono).
      if (last >= 0) expect(i - last, lessThanOrEqualTo(3), reason: seen.join(' | '));
      last = i;
    }
    // ignore: avoid_print
    print(seen.join('\n'));
  });

  test('una voz en el limite bajo/baritono nunca sale baritono ligero', () {
    for (var lo = 40; lo <= 43; lo++) {
      final c = classifyVoice(
        isMale: true,
        notes: [for (var m = lo; m <= lo + 25; m++) SungNote(midi: m, accuracy: 85, stability: 80)],
      );
      expect(c.subtype, isNot(anyOf('Barítono ligero', 'Barítono Martin')), reason: '$lo -> ${c.subtype}');
    }
  });

  test('un microfono brillante no convierte a una voz de bajo-baritono en baritono ligero', () {
    // Timbre claro y liviano (como lo "oye" un celular con mucho agudo).
    const bright = HarmonicProfile(
      amplitudesDb: [0, -9, -14, -18, -22, -26],
      h1h2Db: 9,
      alphaRatioDb: -6,
      centroidHz: 1400,
      strongHarmonics: 5,
      ringDb: -10,
    );
    for (var lo = 40; lo <= 43; lo++) {
      final c = classifyVoice(
        speakingF0Hz: 100,
        speechTimbre: bright,
        isMale: true,
        notes: [for (var m = lo; m <= lo + 25; m++) SungNote(midi: m, accuracy: 85, stability: 80)],
      );
      expect(c.subtype, isNot(anyOf('Barítono ligero', 'Barítono Martin')), reason: '$lo -> ${c.subtype}');
    }
  });
}
