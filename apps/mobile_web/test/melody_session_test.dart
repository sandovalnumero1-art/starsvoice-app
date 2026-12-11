import 'package:audio_engine/audio_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/melody_session.dart';
import 'package:mobile_web/widgets/melody_lane.dart';

PitchExerciseEngine _engine() => PitchExerciseEngine(inTuneCentsThreshold: 35, closeCentsThreshold: 90);

void main() {
  test('pares cantá conmigo + tu turno, suben medio tono y cambian de vocal', () {
    final rounds = buildMelodyRounds([60, 62, 64, 62, 60], 900);
    expect(rounds.length, 6);
    expect([for (final r in rounds) r.guided], [true, false, true, false, true, false]);
    expect([for (final r in rounds) r.keyShift], [0, 0, 1, 1, 2, 2]);
    expect([for (final r in rounds) r.vowel], ['A', 'A', 'E', 'E', 'U', 'U']);
    expect(rounds[2].notes.first, 61);
  });

  test('frases largas: menos vueltas', () {
    expect(buildMelodyRounds(List.filled(12, 60), 1000).length, 2);
  });

  test('linea de tiempo continua: vueltas seguidas con respiracion, sin huecos raros', () {
    final s = MelodySession(buildMelodyRounds([60, 64, 67], 1000));
    expect(s.segments.length, 18);
    expect(s.roundStarts.first, MelodySession.leadMs);
    // La primera respiracion antes de "tu turno" es la larga.
    expect(s.roundStarts[1] - s.roundEnds[0], 1800);
    expect(s.roundStarts[2] - s.roundEnds[1], 1000);
    expect(s.totalMs, s.roundEnds.last + MelodySession.tailMs);
    expect(s.firstTurn, 1);
    expect(s.inGapBefore(1, s.roundEnds[0] + 10), isTrue);
    expect(s.inGapBefore(1, s.roundStarts[1] + 10), isFalse);
    expect(s.roundAt(s.roundEnds[0] + 10), 1);
    expect(s.lowMidi, 60);
    expect(s.highMidi, 69);
  });

  test('la bolita va en escalones con curvas suaves', () {
    final s = MelodySession([const MelodyRound(notes: [60, 64], noteMs: 1000, vowel: 'A', guided: true, keyShift: 0)]);
    final a = s.segments[0], b = s.segments[1];
    expect(s.guideAt(0), 60);
    expect(s.guideAt(a.start + 400), 60);
    final mid = s.guideAt(b.start);
    expect(mid, greaterThan(60));
    expect(mid, lessThan(64));
    expect(s.guideAt(b.start + 400), 64);
    expect(s.segmentAt(b.start + 10), 1);
    expect(s.segmentAt(10), isNull);
    // Sin saltos: la curva es continua.
    var last = s.guideAt(a.start);
    for (var t = a.start; t < b.end; t += 5) {
      final v = s.guideAt(t);
      expect((v - last).abs(), lessThan(0.5));
      last = v;
    }
  });

  test('tu turno: nota bien cantada es correcta, silencio es fallada', () {
    final s = MelodySession([const MelodyRound(notes: [60, 67], noteMs: 1000, vowel: 'A', guided: false, keyShift: 0)]);
    final a = s.segments[0];
    final trace = <VoicePoint>[for (var t = a.start; t < a.end; t += 12) (t + voiceLatencyMs, 60.05)];
    final res = s.judgeRound(0, trace, _engine());
    expect(res[0].judgement, NoteJudgement.correct);
    expect(res[0].timingOffsetMs!.abs(), lessThan(50));
    expect(res[1].judgement, NoteJudgement.missed);
  });

  test('toque de piano en tu turno: no cuenta como voz ni adelanta la entrada', () {
    final s = MelodySession([const MelodyRound(notes: [60, 67], noteMs: 1000, vowel: 'A', guided: false, keyShift: 0)]);
    final a = s.segments[0], b = s.segments[1];
    // Nota 1: solo suena el toque del piano (250 ms) y el usuario no canta.
    // Nota 2: el piano toca y el usuario canta a tiempo.
    final trace = <VoicePoint>[
      for (var t = a.start; t < a.start + 250; t += 12) (t + voiceLatencyMs, 60.0),
      for (var t = b.start; t < b.end; t += 12) (t + voiceLatencyMs, 67.05),
    ];
    final res = s.judgeRound(0, trace, _engine(), guideMs: 250);
    expect(res[0].judgement, NoteJudgement.missed);
    expect(res[1].judgement, NoteJudgement.correct);
    expect(res[1].timingOffsetMs!.abs(), lessThan(50));
  });

  test('cantada una octava abajo se pliega a la nota', () {
    final s = MelodySession([const MelodyRound(notes: [64], noteMs: 1000, vowel: 'A', guided: false, keyShift: 0)]);
    final a = s.segments[0];
    final trace = <VoicePoint>[for (var t = a.start; t < a.end; t += 12) (t + voiceLatencyMs, 52.4)];
    expect(s.judgeRound(0, trace, _engine()).single.judgement, NoteJudgement.sharp);
  });

  test('cancion: notas con su momento exacto, la estrellita las recorre y se encienden', () {
    final s = MelodySession.timed([(60, 1000, 1500), (64, 1500, 2400), (79, 6000, 6800)]);
    expect(s.segments.length, 3);
    expect(s.segmentAt(1600), 1);
    expect(s.segmentAt(3000), isNull);
    expect(s.guideAt(2000), 64);
    final lane = MelodyLaneState()..setSession(s);
    // Rango amplio (19 semitonos): la vista sigue a las notas cercanas.
    expect(lane.viewHi, 64);
    for (var t = 1500.0; t < 2400; t += 20) {
      lane.tick(t);
      lane.addVoice(t + voiceLatencyMs, 64.1);
    }
    expect(lane.bursts.containsKey(1), isTrue);
    lane.dispose();
  });
}
