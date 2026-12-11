import 'dart:convert';
import 'dart:io';

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:test/test.dart';

const ok = {
  'soprano': [VoiceType.soprano],
  'mezzo': [VoiceType.mezzosoprano],
  'baritone': [VoiceType.baritono],
  'tenor': [VoiceType.tenor],
  'bass': [VoiceType.bajo],
  'bass-baritone': [VoiceType.bajo, VoiceType.baritono],
  'countertenor': [VoiceType.tenor],
};

void main() {
  final root = Platform.environment['VOCALSET'];
  test('habla', () {
    if (root == null) return;
    final d = (jsonDecode(File('$root/features.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();
    var top1 = 0, top2 = 0, m1 = 0, m2 = 0, mN = 0;
    for (final x in d) {
      final c = classifyVoice(
        speakingF0Hz: (x['f0'] as num).toDouble(),
        formantDispersionHz: (x['dF'] as num).toDouble(),
        formant1Hz: (x['f1'] as num).toDouble(),
        formant2Hz: (x['f2'] as num).toDouble(),
        isMale: x['male'] as bool,
      );
      final want = ok[x['label']]!;
      final r = c.familyRanking;
      final h1 = want.contains(r[0].$1);
      final h2 = h1 || want.contains(r[1].$1);
      if (h1) top1++;
      if (h2) top2++;
      if (x['male'] as bool) {
        mN++;
        if (h1) m1++;
        if (h2) m2++;
      }
      // ignore: avoid_print
      print('${x['id']} ${x['label']} -> ${r[0].$1.name} ${(r[0].$2 * 100).round()}% / ${r[1].$1.name} ${(r[1].$2 * 100).round()}%  ${h1 ? 'OK' : (h2 ? 'top2' : 'X')}');
    }
    // ignore: avoid_print
    print('TOTAL top1 $top1/${d.length} top2 $top2/${d.length} | HOMBRES top1 $m1/$mN top2 $m2/$mN');
  });
}
