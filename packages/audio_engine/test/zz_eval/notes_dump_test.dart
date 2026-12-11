import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'wav.dart';

void main() {
  final root = Platform.environment['VOCALSET'];
  test('notes dump', () {
    if (root == null) return;
    final out = <String, List<Map<String, Object?>>>{};
    for (final dir in Directory('$root/FULL').listSync().whereType<Directory>()) {
      final name = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
      final notes = <Map<String, Object?>>[];
      for (final sub in ['long_tones/straight', 'scales/straight', 'arpeggios/straight']) {
        final d = Directory('${dir.path}/$sub');
        if (!d.existsSync()) continue;
        for (final f in d.listSync().whereType<File>()) {
          final w = readWav(f.path);
          if (w == null) continue;
          for (final n in heldNotes(w.$1, w.$2)) {
            final t = n.timbre;
            notes.add({
              'src': sub.split('/').first, 'midi': n.midi, 'stab': n.stability,
              'h1h2': t?.h1h2Db, 'alpha': t?.alphaRatioDb, 'harm': t?.strongHarmonics, 'ring': t?.ringDb,
              'slope': t?.slopeDbPerOctave, 'cent': t?.centroidHz,
            });
          }
        }
      }
      out[name] = notes;
    }
    File('$root/notes.json').writeAsStringSync(jsonEncode(out));
  }, timeout: const Timeout(Duration(minutes: 20)));
}
