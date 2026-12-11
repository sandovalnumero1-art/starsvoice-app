// Cuantas notas reales "corrige" fixSubharmonicOctave (deberian ser ~0).
import 'dart:io';

import 'package:audio_engine/audio_engine.dart';
import 'package:test/test.dart';

import 'wav.dart';

void main() {
  final root = Platform.environment['VOCALSET'];
  test('subarmonicos en VocalSet', () {
    if (root == null) return;
    var total = 0, fixed = 0, lowTotal = 0;
    final cases = <String>[];
    for (final f in Directory('$root/FULL').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.wav'))) {
      final w = readWav(f.path);
      if (w == null) continue;
      final notes = heldNotes(w.$1, w.$2);
      if (notes.isEmpty) continue;
      final low = notes.map((n) => n.midi).reduce((a, b) => a < b ? a : b);
      for (final n in notes) {
        total++;
        if (n.midi <= low + 2) lowTotal++;
        final g = fixSubharmonicOctave(n);
        if (g.midi != n.midi) {
          fixed++;
          cases.add('${f.path.split(RegExp(r'[\/]')).last} ${n.midi}->${g.midi} ${n.timbre!.amplitudesDb.take(6).map((x) => x.round()).toList()}');
        }
      }
    }
    // ignore: avoid_print
    print('notas $total (graves $lowTotal) corregidas $fixed\n${cases.take(30).join('\n')}');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
