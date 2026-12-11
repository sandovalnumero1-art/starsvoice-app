import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';

/// Una vuelta del ejercicio: las notas (ya en su tono), la vocal y si es
/// guiada (suena el piano, no se puntua) o "tu turno" (solo la voz, se
/// puntua).
class MelodyRound {
  const MelodyRound({
    required this.notes,
    required this.noteMs,
    required this.vowel,
    required this.guided,
    required this.keyShift,
  });

  final List<int> notes;
  final int noteMs;
  final String vowel;
  final bool guided;

  /// Semitonos que se subio respecto del tono elegido.
  final int keyShift;
}

/// Arma las vueltas: pares "cantá conmigo" + "tu turno" en el mismo tono;
/// cada par sube medio tono y cambia de vocal (A, E, U...).
List<MelodyRound> buildMelodyRounds(List<int> notes, int noteMs) {
  const vowels = ['A', 'E', 'U', 'I', 'O'];
  final phraseMs = notes.length * noteMs;
  final pairs = phraseMs <= 6000 ? 3 : (phraseMs <= 10000 ? 2 : 1);
  return [
    for (var p = 0; p < pairs; p++)
      for (final guided in [true, false])
        MelodyRound(
          notes: [for (final n in notes) n + p],
          noteMs: noteMs,
          vowel: vowels[p % vowels.length],
          guided: guided,
          keyShift: p,
        ),
  ];
}

/// Una nota en la linea de tiempo global (ms desde el comienzo).
class MelodySegment {
  const MelodySegment({required this.round, required this.index, required this.midi, required this.start, required this.end});
  final int round;
  final int index;
  final int midi;
  final double start;
  final double end;
}

/// Lectura de la voz: instante global (ms) y altura MIDI continua.
typedef VoicePoint = (double t, double midi);

/// Latencia aproximada entre que se canta y llega la lectura.
const voiceLatencyMs = 90.0;

/// Todo el ejercicio como UNA linea de tiempo continua (como el video de
/// referencia): las vueltas van una detras de otra, con una respiracion
/// entre medio, y la bolita nunca se detiene.
class MelodySession {
  MelodySession(this.rounds) {
    var t = leadMs;
    for (var r = 0; r < rounds.length; r++) {
      if (r > 0) t += gapBefore(r);
      roundStarts.add(t);
      final round = rounds[r];
      for (var i = 0; i < round.notes.length; i++) {
        segments.add(
          MelodySegment(round: r, index: i, midi: round.notes[i], start: t, end: t + round.noteMs),
        );
        t += round.noteMs;
      }
      roundEnds.add(t);
    }
    totalMs = t + tailMs;
    final all = [for (final s in segments) s.midi];
    lowMidi = all.reduce(math.min);
    highMidi = all.reduce(math.max);
  }

  /// Una cancion: cada nota con su momento exacto (ms), todas para cantar.
  MelodySession.timed(List<(int, double, double)> notes)
    : rounds = [
        MelodyRound(notes: [for (final n in notes) n.$1], noteMs: 0, vowel: '', guided: false, keyShift: 0),
      ] {
    for (var i = 0; i < notes.length; i++) {
      final (midi, start, end) = notes[i];
      segments.add(MelodySegment(round: 0, index: i, midi: midi, start: start, end: end));
    }
    roundStarts.add(notes.first.$2);
    roundEnds.add(notes.last.$3);
    totalMs = notes.last.$3 + tailMs;
    final all = [for (final s in segments) s.midi];
    lowMidi = all.reduce(math.min);
    highMidi = all.reduce(math.max);
  }

  /// Entrada antes de la primera nota y cola al final.
  static const leadMs = 900.0;
  static const tailMs = 700.0;

  /// Cuanto tarda la bolita en ir de una nota a la otra (curva suave).
  static const glideMs = 170.0;

  final List<MelodyRound> rounds;
  final List<MelodySegment> segments = [];
  final List<double> roundStarts = [];
  final List<double> roundEnds = [];
  late final double totalMs;
  late final int lowMidi;
  late final int highMidi;

  /// Respiracion antes de la vuelta [r]: mas larga antes del primer
  /// "tu turno" (para el cartel), corta en el resto.
  double gapBefore(int r) {
    final round = rounds[r];
    if (!round.guided) return r == 1 ? 1800 : 1100;
    return 1000;
  }

  /// Indice de la primera vuelta "tu turno".
  int get firstTurn => rounds.indexWhere((r) => !r.guided);

  /// Vuelta que esta sonando o la proxima (en una respiracion).
  int roundAt(double t) {
    for (var r = 0; r < rounds.length; r++) {
      if (t < roundEnds[r]) return r;
    }
    return rounds.length - 1;
  }

  /// true si [t] cae en la respiracion antes de la vuelta [r].
  bool inGapBefore(int r, double t) => t < roundStarts[r] && (r == 0 || t >= roundEnds[r - 1]);

  /// Nota que suena en [t], o null.
  int? segmentAt(double t) {
    for (var i = 0; i < segments.length; i++) {
      final s = segments[i];
      if (t >= s.start && t < s.end) return i;
      if (s.start > t) return null;
    }
    return null;
  }

  /// Altura de la bolita en [t]: escalones con curvas suaves entre notas
  /// (y entre vueltas), como la linea del video.
  double guideAt(double t) {
    if (segments.isEmpty) return 60;
    if (t <= segments.first.start) {
      final first = segments.first;
      return first.midi.toDouble();
    }
    // Ultimo segmento que ya empezo.
    var i = 0;
    while (i + 1 < segments.length && segments[i + 1].start <= t) {
      i++;
    }
    final cur = segments[i];
    final next = i + 1 < segments.length ? segments[i + 1] : null;
    double ease(double x) => x * x * (3 - 2 * x);
    // Llegando a la siguiente: desliz que empieza un poco antes.
    if (next != null && t > next.start - glideMs * 0.5) {
      final k = ((t - (next.start - glideMs * 0.5)) / glideMs).clamp(0.0, 1.0);
      return cur.midi + (next.midi - cur.midi) * ease(k);
    }
    // Recien entrando a esta nota: termina el desliz que vino de la anterior.
    if (i > 0 && t < cur.start + glideMs * 0.5) {
      final prev = segments[i - 1];
      final k = ((t - (cur.start - glideMs * 0.5)) / glideMs).clamp(0.0, 1.0);
      return prev.midi + (cur.midi - prev.midi) * ease(k);
    }
    return cur.midi.toDouble();
  }

  /// Juzga cada nota de la vuelta [r] con lo que se canto en su tramo: se
  /// descarta el ataque (primer 30%) y se usa la mediana.
  ///
  /// [guideMs]: en tu turno suena un toque corto de piano al empezar cada
  /// nota; lo que el microfono oye en ese tramo no cuenta (ni para la
  /// afinacion, que ya descarta el 30% inicial, ni para la entrada).
  List<NoteAttemptResult> judgeRound(int r, List<VoicePoint> trace, PitchExerciseEngine engine, {double guideMs = 0}) {
    final out = <NoteAttemptResult>[];
    for (final s in segments.where((s) => s.round == r)) {
      final from = s.start + (s.end - s.start) * 0.3 + voiceLatencyMs;
      final to = s.end + voiceLatencyMs;
      final midis = <double>[
        for (final (t, m) in trace)
          if (t >= from && t <= to) NoteJudge.foldToTarget(m, s.midi),
      ]..sort();
      if (midis.length < 4) {
        out.add(engine.judgeNote(targetMidi: s.midi));
        continue;
      }
      final median = midis[midis.length ~/ 2];
      double? onset;
      for (final (t, m) in trace) {
        if (t < s.start - 250 || t > to) continue;
        if (guideMs > 0 && t - voiceLatencyMs < s.start + guideMs) continue;
        if ((NoteJudge.foldToTarget(m, s.midi) - s.midi).abs() <= 0.6) {
          onset = t - voiceLatencyMs - s.start - guideMs;
          break;
        }
      }
      out.add(
        engine.judgeNote(
          targetMidi: s.midi,
          detectedHz: 440 * math.pow(2, (median - 69) / 12).toDouble(),
          timingOffsetMs: onset,
        ),
      );
    }
    return out;
  }
}
