import 'dart:convert';
import 'dart:io';

import 'package:audio_engine/audio_engine.dart';
import 'package:test/test.dart';

import 'eval_test.dart' show labels;
import 'wav.dart';

void main() {
  final root = Platform.environment['VOCALSET'];
  test('dump', () {
    if (root == null) return;
    final out = <Map<String, Object?>>[];
    for (final dir in Directory('$root/FULL').listSync().whereType<Directory>()) {
      final name = dir.path.split(RegExp(r'[\/]')).last;
      final id = name.startsWith('female') ? 'f${name.substring(6)}' : 'm${name.substring(4)}';
      for (final f in Directory('${dir.path}/excerpts/spoken').listSync().whereType<File>()) {
        final w = readWav(f.path)!;
        final r = VoiceAnalyzer().analyze(w.$1, w.$2)!;
        out.add({
          'id': id, 'label': labels[id], 'male': id.startsWith('m'),
          'f0': r.medianFrequencyHz, 'p10': r.lowFrequencyHz, 'p90': r.highFrequencyHz,
          'dF': r.formantDispersionHz, 'f1': r.formant1Hz, 'f2': r.formant2Hz, 'f3': r.formant3Hz,
          'h1h2': r.timbre?.bestH1H2Db, 'alpha': r.timbre?.alphaRatioDb, 'q': r.quality,
        });
      }
    }
    File('$root/features.json').writeAsStringSync(const JsonEncoder.withIndent(' ').convert(out));
  });
}
