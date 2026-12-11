import 'dart:math' as math;

import 'harmonic_analyzer.dart';
import 'live_pitch_tracker.dart';
import 'voice_classifier.dart';

enum VocalRangeTestPhase { descending, ascending, finished }

/// Maquina de estados de la prueba de rango vocal: reproduce una nota de
/// referencia, el usuario la imita, y segun si la alcanzo o no decide la
/// proxima nota. Primero desciende desde la nota de partida hasta el
/// limite grave, despues asciende hasta el limite agudo.
///
/// No hace deteccion de audio: solo recibe si el intento actual "matcheo"
/// (lo decide quien orquesta la UI, comparando el pitch detectado contra
/// currentTargetMidi) y decide que pasa despues.
class VocalRangeTest {
  VocalRangeTest({
    this.startMidi = 60, // C4
    this.maxAttemptsPerNote = 2,
  }) : _phase = VocalRangeTestPhase.descending,
       currentTargetMidi = startMidi;

  final int startMidi;
  final int maxAttemptsPerNote;

  VocalRangeTestPhase _phase;
  VocalRangeTestPhase get phase => _phase;

  int currentTargetMidi;
  int _attemptsOnCurrentNote = 0;

  int? lowestConfirmedMidi;
  int? highestConfirmedMidi;

  /// Reintento de un solo extremo: al terminar esa fase la prueba termina.
  bool _singlePhase = false;

  bool get isFinished => _phase == VocalRangeTestPhase.finished;

  /// Rehace un extremo (el grave si [low], si no el agudo). Arranca unas
  /// notas antes del extremo anterior (sin pasar la nota de partida) y al
  /// terminar esa fase la prueba vuelve a quedar terminada. Devuelve la
  /// nota desde la que se reintenta: lo confirmado antes mas alla de esa
  /// nota se descarta.
  int retryExtreme({required bool low}) {
    _singlePhase = true;
    _attemptsOnCurrentNote = 0;
    if (low) {
      _phase = VocalRangeTestPhase.descending;
      currentTargetMidi = math.min(startMidi, (lowestConfirmedMidi ?? startMidi) + 3);
      lowestConfirmedMidi = null;
    } else {
      _phase = VocalRangeTestPhase.ascending;
      currentTargetMidi = math.max(startMidi + 1, (highestConfirmedMidi ?? startMidi + 1) - 3);
      highestConfirmedMidi = null;
    }
    return currentTargetMidi;
  }

  /// Registra el resultado del intento actual y avanza el estado.
  /// [matched] = si el usuario logro cantar una nota clara cerca del
  /// objetivo (lo decide la UI comparando contra PitchDetector/NoteMatch).
  void submitAttempt({required bool matched}) {
    if (isFinished) return;

    if (matched) {
      _attemptsOnCurrentNote = 0;
      if (_phase == VocalRangeTestPhase.descending) {
        lowestConfirmedMidi = currentTargetMidi;
        currentTargetMidi -= 1;
      } else {
        highestConfirmedMidi = currentTargetMidi;
        currentTargetMidi += 1;
      }
      return;
    }

    _attemptsOnCurrentNote++;
    if (_attemptsOnCurrentNote < maxAttemptsPerNote) return;

    _attemptsOnCurrentNote = 0;
    if (_phase == VocalRangeTestPhase.descending && !_singlePhase) {
      _phase = VocalRangeTestPhase.ascending;
      currentTargetMidi = startMidi + 1;
    } else {
      _phase = VocalRangeTestPhase.finished;
    }
  }
}

/// Una nota SOSTENIDA valida de la prueba de rango: un tramo continuo de
/// lecturas dentro de +-[SustainedNoteDetector.toleranceCents] de su
/// mediana, con voz clara y energia suficiente.
class HeldNote {
  HeldNote({
    required this.medianMidi,
    required this.startSeconds,
    required this.endSeconds,
    required this.meanClarity,
    required this.medianRms,
    required List<double> midis,
    this.runId = 0,
  }) : midi = medianMidi.round(),
       cents = [for (final m in midis) (m - medianMidi.round()) * 100];

  /// Nota (MIDI entero) que se sostuvo.
  final int midi;

  /// Centro del tramo con decimales (mediana).
  final double medianMidi;
  final double startSeconds;
  final double endSeconds;
  final double meanClarity;
  final double medianRms;

  /// Desvio de cada lectura respecto de [midi], en cents.
  final List<double> cents;

  /// Identifica el tramo (para asociarle el timbre medido mientras sonaba).
  final int runId;

  double get durationSeconds => endSeconds - startSeconds;
  double get frequencyHz => midiToHz(medianMidi);

  /// Afinacion media respecto de la nota (negativo = calado).
  double get centsOff => (medianMidi - midi) * 100;

  /// 0 cents de desvio medio = 100; 50 cents = 0.
  double get accuracy {
    final meanAbs = cents.map((c) => c.abs()).reduce((a, b) => a + b) / cents.length;
    return (100 - meanAbs * 2).clamp(0.0, 100.0);
  }

  /// 100 = sin temblor; baja con la dispersion de la afinacion.
  double get stability {
    final mean = cents.reduce((a, b) => a + b) / cents.length;
    final variance = cents.map((c) => (c - mean) * (c - mean)).reduce((a, b) => a + b) / cents.length;
    return (100 - math.sqrt(variance) * 3).clamp(0.0, 100.0);
  }
}

/// Decide que notas se SOSTUVIERON de verdad durante la prueba de rango.
///
/// Un extremo no es un pico momentaneo: una nota cuenta solo si se mantiene
/// [minHoldSeconds] seguidos (medido entre lecturas, que ya promedian una
/// ventana de ~90 ms) dentro de +-[toleranceCents] del centro del tramo,
/// con claridad >= [minClarity] y energia >= [minRms]. Lecturas sueltas
/// fuera de margen (un salto de octava, un chirrido, un golpe) se toleran
/// mientras no duren mas de [maxGapSeconds]; si duran mas, el tramo se
/// corta. Asi no cuentan gritos ni chirridos de un instante ni el ruido
/// grave del microfono (que no es periodico y no da claridad).
///
/// Modo guiado: con [referenceMidi] (la nota que toco el piano) se ignoran
/// las lecturas hasta [ignoreUntilSeconds] y se descarta el tramo que tiene
/// la misma nota que el piano, empieza enseguida y se apaga como una cuerda
/// (la cola o el eco del piano, no la voz).
class SustainedNoteDetector {
  SustainedNoteDetector({
    this.minHoldSeconds = 0.35,
    this.toleranceCents = 50,
    this.maxGapSeconds = 0.09,
    this.minClarity = 0.7,
    this.minRms = 0.0015,
    this.referenceMidi,
    this.ignoreUntilSeconds = 0,
  });

  final double minHoldSeconds;
  final double toleranceCents;
  final double maxGapSeconds;
  final double minClarity;
  final double minRms;
  final int? referenceMidi;
  final double ignoreUntilSeconds;

  final _run = <PitchReading>[];
  final _outliers = <PitchReading>[];
  final _notes = <HeldNote>[];
  int _runId = 0;
  PitchReading? _lastReading;

  /// Notas sostenidas validas ya terminadas (en orden).
  List<HeldNote> get notes => List.unmodifiable(_notes);

  /// Identificador del tramo en curso (cambia cada vez que empieza otro).
  int get runId => _runId;

  /// Ultima lectura recibida (para mostrar en vivo), aunque no cuente.
  PitchReading? get lastReading => _lastReading;

  /// Centro (mediana) del tramo en curso, o null si no hay.
  double? get runCenterMidi => _run.isEmpty ? null : _median([for (final r in _run) r.midi]);

  /// Cuanto se sostuvo el tramo en curso respecto de [minHoldSeconds] (0-1).
  double get holdProgress =>
      _run.length < 2 ? 0 : ((_run.last.seconds - _run.first.seconds) / minHoldSeconds).clamp(0.0, 1.0);

  /// El tramo en curso, si ya alcanza para contar como nota sostenida.
  HeldNote? get current => _validate(_run);

  /// La nota sostenida mas grave (incluye el tramo en curso).
  HeldNote? get lowest => _extreme(low: true);

  /// La nota sostenida mas aguda (incluye el tramo en curso).
  HeldNote? get highest => _extreme(low: false);

  /// Suma una lectura del [LivePitchTracker]. Devuelve el tramo en curso
  /// si ya es una nota sostenida valida.
  HeldNote? add(PitchReading r) {
    if (r.seconds < ignoreUntilSeconds) return null;
    _lastReading = r;
    final usable = r.clarity >= minClarity && r.rms >= minRms;
    final lastIn = _run.isEmpty ? null : _run.last;
    if (lastIn != null && r.seconds - lastIn.seconds > maxGapSeconds) {
      // Hueco o desvio demasiado largo: el tramo termino. Las lecturas
      // fuera de margen recientes pueden ser el comienzo del siguiente.
      final seed = [
        for (final o in _outliers)
          if (r.seconds - o.seconds <= maxGapSeconds && (o.midi - r.midi).abs() * 100 <= toleranceCents) o,
      ];
      _close();
      _run.addAll(seed);
    }
    if (!usable) return current;
    final center = runCenterMidi;
    if (center == null || (r.midi - center).abs() * 100 <= toleranceCents) {
      _run.add(r);
      _outliers.clear();
    } else {
      _outliers.add(r);
    }
    return current;
  }

  /// Termina el tramo en curso (fin de la escucha) y devuelve todas las
  /// notas sostenidas validas.
  List<HeldNote> finish() {
    _close();
    return notes;
  }

  /// Descarta todo (reintentar un extremo).
  void clear() {
    _run.clear();
    _outliers.clear();
    _notes.clear();
    _lastReading = null;
    _runId++;
  }

  void _close() {
    final note = _validate(_run);
    if (note != null) _notes.add(note);
    _run.clear();
    _outliers.clear();
    _runId++;
  }

  HeldNote? _validate(List<PitchReading> run) {
    if (run.length < 3) return null;
    final duration = run.last.seconds - run.first.seconds;
    if (duration < minHoldSeconds) return null;
    final center = _median([for (final r in run) r.midi]);
    final clarity = run.map((r) => r.clarity).reduce((a, b) => a + b) / run.length;
    final rms = _median([for (final r in run) r.rms]);
    if (clarity < minClarity || rms < minRms) return null;
    if (_looksLikePianoTail(run, center)) return null;
    return HeldNote(
      medianMidi: center,
      startSeconds: run.first.seconds,
      endSeconds: run.last.seconds,
      meanClarity: clarity,
      medianRms: rms,
      midis: [for (final r in run) r.midi],
      runId: _runId,
    );
  }

  /// Misma nota que el piano (en cualquier octava), arranca apenas se
  /// empieza a escuchar y la energia cae como la de una cuerda que se apaga
  /// (la voz sostenida se mantiene pareja).
  bool _looksLikePianoTail(List<PitchReading> run, double center) {
    final ref = referenceMidi;
    if (ref == null) return false;
    var d = (center - ref) % 12;
    if (d > 6) d -= 12;
    if (d.abs() * 100 > 60) return false;
    if (run.first.seconds > ignoreUntilSeconds + 0.6) return false;
    final q = math.max(1, run.length ~/ 4);
    final first = _median([for (final r in run.take(q)) r.rms]);
    final last = _median([for (final r in run.skip(run.length - q)) r.rms]);
    return last < first * 0.5;
  }

  HeldNote? _extreme({required bool low}) {
    HeldNote? best;
    for (final n in [..._notes, ?current]) {
      if (best == null ||
          (low ? n.midi < best.midi : n.midi > best.midi) ||
          (n.midi == best.midi && n.accuracy > best.accuracy)) {
        best = n;
      }
    }
    return best;
  }
}

/// Resumen numerico del rango medido.
class VocalRangeSummary {
  VocalRangeSummary({required this.lowestMidi, required this.highestMidi, double? lowestHz, double? highestHz})
    : lowestHz = lowestHz ?? midiToHz(lowestMidi.toDouble()),
      highestHz = highestHz ?? midiToHz(highestMidi.toDouble());

  final int lowestMidi;
  final int highestMidi;

  /// Frecuencias medidas (o las de las notas si no se midieron).
  final double lowestHz;
  final double highestHz;

  int get semitones => highestMidi - lowestMidi;
  double get octaves => semitones / 12;

  /// Tesitura comoda sugerida: la zona interior del rango, sin el ~20%
  /// mas grave ni el ~25% mas agudo (los extremos se alcanzan pero no se
  /// sostienen comodos). Si la clasificacion midio una tesitura ([measured])
  /// dentro del rango y mas angosta que el, se usa esa.
  NoteSpan comfortable({NoteSpan? measured}) {
    if (measured != null &&
        measured.low >= lowestMidi &&
        measured.high <= highestMidi &&
        measured.high - measured.low >= 3 &&
        measured.high - measured.low < semitones) {
      return measured;
    }
    if (semitones < 6) return NoteSpan(lowestMidi, highestMidi);
    final low = lowestMidi + (semitones * 0.2).round();
    final high = highestMidi - (semitones * 0.25).round();
    return NoteSpan(low, math.max(low + 2, high));
  }
}

double _median(List<double> values) {
  final sorted = List<double>.from(values)..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
}

/// Notas en las que se puede confiar para el rango: se pelan los extremos
/// que salieron desafinados o temblando, y los que quedaron aislados (mas
/// de 4 semitonos de la siguiente) sin cantarse bien. Suelen ser un salto
/// de octava del detector, un grito o un chirrido, y corrian el rango y el
/// tipo de voz.
List<SungNote> trustedNotes(List<SungNote> notes) {
  final sorted = List<SungNote>.from(notes)..sort((a, b) => a.midi.compareTo(b.midi));
  bool weak(SungNote n) => n.accuracy < 35 || n.stability < 25;
  bool shaky(SungNote n) => n.accuracy < 60 || n.stability < 50;
  while (sorted.length > 2) {
    final first = sorted.first;
    if (weak(first) || (sorted[1].midi - first.midi > 4 && shaky(first))) {
      sorted.removeAt(0);
      continue;
    }
    final last = sorted.last;
    if (weak(last) || (last.midi - sorted[sorted.length - 2].midi > 4 && shaky(last))) {
      sorted.removeLast();
      continue;
    }
    break;
  }
  return sorted;
}

/// Corrige notas leidas una octava abajo. Si en la nota detectada casi no
/// hay energia en los armonicos impares (1, 3, 5, 7) y si en los pares, la
/// voz real suena al doble: el detector tomo un subarmonico (pasa en graves
/// con microfonos de celular). En una voz real con la fundamental debil
/// (microfono que corta graves) el 3 y el 5 siguen presentes y no se toca.
SungNote fixSubharmonicOctave(SungNote n) {
  final a = n.timbre?.amplitudesDb;
  if (a == null || a.length < 6) return n;
  double mean(List<double> v) => v.reduce((x, y) => x + y) / v.length;
  final odd = [for (var k = 0; k < a.length && k < 8; k += 2) a[k]];
  final even = [for (var k = 1; k < a.length && k < 8; k += 2) a[k]];
  if (mean(even) - mean(odd) < 15 || odd.skip(1).any((x) => x > -18)) return n;
  final top = even.reduce(math.max);
  final amps = [for (var k = 1; k < a.length; k += 2) a[k] - top];
  final t = n.timbre!;
  return SungNote(
    midi: n.midi + 12,
    accuracy: n.accuracy,
    stability: n.stability,
    timbre: HarmonicProfile(
      amplitudesDb: amps,
      h1h2Db: amps[0] - amps[1],
      alphaRatioDb: t.alphaRatioDb,
      centroidHz: t.centroidHz,
      strongHarmonics: amps.where((x) => x > -30).length,
      ringDb: t.ringDb,
      slopeDbPerOctave: t.slopeDbPerOctave,
    ),
  );
}

/// [fixSubharmonicOctave] a todas las notas; si dos quedan en la misma
/// altura, se conserva la mejor afinada.
List<SungNote> fixSubharmonicOctaves(List<SungNote> notes) {
  final byMidi = <int, SungNote>{};
  for (final n in notes.map(fixSubharmonicOctave)) {
    final old = byMidi[n.midi];
    if (old == null || n.accuracy > old.accuracy) byMidi[n.midi] = n;
  }
  return byMidi.values.toList();
}
