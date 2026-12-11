// Evaluacion con voces reales (VocalSet, CC-BY 4.0). No es parte de la
// suite normal: corre solo si existe la variable VOCALSET.
import 'dart:io';

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:test/test.dart';

import 'wav.dart';

const labels = {
  'f1': 'soprano', 'f2': 'soprano', 'f3': 'soprano', 'f4': 'soprano', 'f5': 'mezzo',
  'f6': 'soprano', 'f7': 'soprano', 'f8': 'mezzo', 'f9': 'soprano',
  'm1': 'baritone', 'm2': 'tenor', 'm3': 'tenor', 'm4': 'bass', 'm5': 'baritone',
  'm6': 'baritone', 'm7': 'tenor', 'm8': 'bass', 'm9': 'countertenor', 'm10': 'bass-baritone', 'm11': 'tenor',
};

bool ok(String label, VoiceClassification c) => switch (label) {
  'soprano' => c.family == VoiceType.soprano,
  'mezzo' => c.family == VoiceType.mezzosoprano,
  'baritone' => c.family == VoiceType.baritono,
  'tenor' => c.family == VoiceType.tenor,
  'bass' => c.family == VoiceType.bajo,
  'bass-baritone' => c.family == VoiceType.bajo || c.family == VoiceType.baritono,
  'countertenor' => c.subtype.startsWith('Contratenor'),
  _ => false,
};

void main() {
  final root = Platform.environment['VOCALSET'];
  test('VocalSet', () {
    if (root == null) return;
    final rows = <String>[];
    var hits = 0, hitsSpeech = 0, n = 0;
    for (final dir in Directory('$root/FULL').listSync().whereType<Directory>().toList()
      ..sort((a, b) => a.path.compareTo(b.path))) {
      final name = dir.path.split(RegExp(r'[\\/]')).last; // female3 / male10
      final id = name.startsWith('female') ? 'f${name.substring(6)}' : 'm${name.substring(4)}';
      final label = labels[id]!;
      final male = id.startsWith('m');

      SpeechAnalysisResult? speech;
      final spoken = Directory('${dir.path}/excerpts/spoken');
      if (spoken.existsSync()) {
        for (final f in spoken.listSync().whereType<File>()) {
          final w = readWav(f.path);
          if (w != null) speech = VoiceAnalyzer().analyze(w.$1, w.$2);
        }
      }

      final byMidi = <int, SungNote>{};
      for (final sub in ['long_tones/straight', 'scales/straight', 'arpeggios/straight']) {
        final d = Directory('${dir.path}/$sub');
        if (!d.existsSync()) continue;
        for (final f in d.listSync().whereType<File>()) {
          final w = readWav(f.path);
          if (w == null) continue;
          for (final note in heldNotes(w.$1, w.$2)) {
            final prev = byMidi[note.midi];
            if (prev == null || note.stability > prev.stability) byMidi[note.midi] = note;
          }
        }
      }
      final notes = trustedNotes(byMidi.values.toList());

      VoiceClassification run({bool sing = true}) => classifyVoice(
        speakingF0Hz: speech?.medianFrequencyHz,
        formant1Hz: speech?.formant1Hz,
        formant2Hz: speech?.formant2Hz,
        speechTimbre: speech?.timbre,
        formantDispersionHz: speech?.formantDispersionHz,
        speechQuality: speech?.quality ?? 1,
        isMale: male,
        voiceInconsistent: speech?.issues.contains(SpeechIssue.inconsistentVoice) ?? false,
        notes: sing ? notes : const [],
      );
      final c = run();
      final cs = run(sing: false);
      n++;
      if (ok(label, c)) hits++;
      if (ok(label, cs)) hitsSpeech++;
      final ms = [for (final x in notes) x.midi]..sort();
      rows.add([
        id.padRight(4),
        label.padRight(13),
        'f0=${speech?.medianFrequencyHz?.round()}'.padRight(8),
        'dF=${speech?.formantDispersionHz?.round()}'.padRight(8),
        'rango=${ms.isEmpty ? '-' : '${midiToNoteName(ms.first)}-${midiToNoteName(ms.last)}'}'.padRight(15),
        'canto:${c.family.name}/${c.subtype}${ok(label, c) ? ' OK' : ' X'}'.padRight(48),
        'habla:${cs.family.name}${ok(label, cs) ? ' OK' : ' X'}',
        'forz=${c.forcedVoice}',
      ].join(' '));
    }
    // ignore: avoid_print
    print(rows.join('\n'));
    // ignore: avoid_print
    print('ACIERTOS con canto: $hits/$n   solo habla: $hitsSpeech/$n');
  }, timeout: const Timeout(Duration(minutes: 30)));
}
