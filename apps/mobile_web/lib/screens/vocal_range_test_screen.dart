import 'dart:async';
import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/microphone_access.dart';
import '../services/piano_player.dart';
import '../services/record_microphone_manager.dart';
import '../services/singer_info_store.dart';
import '../services/students_store.dart';
import '../services/voice_profile_store.dart';
import 'register_test_screen.dart';
import 'vocal_range_result_screen.dart';
import '../l10n/l10n.dart';

/// Prueba de rango vocal interactiva: reproduce una nota, el usuario la
/// canta y la sostiene, y la prueba avanza sola (primero bajando hasta la
/// nota mas grave, despues subiendo hasta la mas aguda). Un piano muestra
/// en vivo la nota objetivo, la que se esta cantando y el rango que se va
/// confirmando. De cada nota alcanzada se mide afinacion, estabilidad y
/// armonicos (para saber si se canto en voz de pecho, mixta o cabeza).
class VocalRangeTestScreen extends StatefulWidget {
  const VocalRangeTestScreen({
    super.key,
    required this.authService,
    required this.repositories,
    this.speech,
    this.student,
    this.guest = false,
  });

  /// Prueba de otra persona desde "Descubrí tu voz": se muestra el resultado
  /// sin guardarlo en ningun lado.
  final bool guest;

  final AuthService authService;
  final AppRepositories repositories;

  /// Si viene, la prueba es para este alumno (Pro): el resultado va a su
  /// carpeta y no toca la voz del usuario.
  final Student? student;

  /// Analisis de la voz hablada (si se hizo antes): mejora la clasificacion
  /// y permite arrancar la prueba cerca de la zona comoda.
  final SpeechAnalysisResult? speech;

  @override
  State<VocalRangeTestScreen> createState() => _VocalRangeTestScreenState();
}

enum _Step { intro, reference, listening, hit, miss, review, finishing }

class _Live {
  const _Live(this.midi, this.cents, {this.hz = 0, this.noteCents = 0});
  final int midi;

  /// Desvio respecto de la nota OBJETIVO (no de la nota cantada).
  final double cents;

  /// Frecuencia medida y desvio respecto de la nota cantada mas cercana.
  final double hz;
  final double noteCents;
}

class _VocalRangeTestScreenState extends State<VocalRangeTestScreen> with TickerProviderStateMixin {
  static const _windowSize = 2048;
  // Medio semitono: con 1 semitono de margen una nota vecina contaba como
  // alcanzada y el rango (y el tipo de voz) salia corrido.
  static const _toleranceCents = 50.0;
  static const _listenFor = Duration(seconds: 4);

  /// Cuanto hay que sostener una nota (entre lecturas, que ya promedian
  /// ~90 ms de audio): un pico momentaneo, un grito o un chirrido no cuentan.
  static const _holdEasy = 0.4;
  static const _holdGuided = 0.45;

  late final VocalRangeTest _test = VocalRangeTest(startMidi: _startMidi());
  final _piano = PianoPlayer();
  final _harmonics = HarmonicAnalyzer(maxHarmonics: 12);
  late final _mic = RecordMicrophoneManager();

  StreamSubscription<Float32List>? _sub;
  Completer<HeldNote?>? _listenCompleter;
  final _buffer = <double>[];
  final _level = ValueNotifier<double>(0);
  final _live = ValueNotifier<_Live?>(null);

  /// Cuanto se lleva sostenida la nota actual (0-1).
  final _hold = ValueNotifier<double>(0);

  /// Notas confirmadas de cada extremo (se pueden rehacer por separado).
  final _lowNotes = <SungNote>[];
  final _highNotes = <SungNote>[];
  List<SungNote> get _notes => [..._lowNotes, ..._highNotes];

  /// Medicion real (Hz) de cada nota confirmada.
  final _heldByMidi = <int, HeldNote>{};

  _Step _step = _Step.intro;
  bool _running = false;
  bool _paused = false;
  bool _stopRequested = false;
  Completer<void>? _resume;
  int _misses = 0;
  String? _banner;

  /// Modo facil: cantas vos lo mas grave y lo mas agudo que te salga (sin
  /// seguir el piano). Modo dificil: el piano te va marcando nota por nota.
  bool _easy = true;
  bool _easyLow = true;
  final _easyBest = ValueNotifier<int?>(null);
  Completer<void>? _easyDone;
  SustainedNoteDetector? _easyDetector;
  final _easyTimbres = <int, List<HarmonicProfile>>{};

  late final _listenRing = AnimationController(vsync: this, duration: _listenFor);
  late final _ripple = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
  late final _burst = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 480));

  /// Nota del tono al hablar (si se midio).
  int? get _speechMidi {
    final hz = widget.speech?.medianFrequencyHz ?? widget.speech?.meanFrequencyHz;
    return hz == null ? null : const FrequencyToNote().convert(hz).midiNote;
  }

  /// Arranca ~4 semitonos arriba del tono al hablar (zona comoda), o La3.
  int _startMidi() {
    final hz = widget.speech?.medianFrequencyHz ?? widget.speech?.meanFrequencyHz;
    if (hz == null) return 57;
    return (const FrequencyToNote().convert(hz).midiNote + 4).clamp(45, 67);
  }

  @override
  void dispose() {
    _running = false;
    _sub?.cancel();
    _mic.dispose();
    _piano.dispose();
    _level.dispose();
    _live.dispose();
    _hold.dispose();
    _easyBest.dispose();
    _listenRing.dispose();
    _ripple.dispose();
    _burst.dispose();
    _shake.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!await ensureMicrophoneAccess(context)) return;
    setState(() {
      _running = true;
      _paused = false;
      _stopRequested = false;
    });
    if (_easy) {
      await _runEasy();
    } else {
      await _runGuided();
    }
    if (mounted) _enterReview();
  }

  Future<void> _runGuided() async {
    while (mounted && !_stopRequested && !_test.isFinished) {
      if (_paused) {
        _resume = Completer<void>();
        await _resume!.future;
        if (!mounted) return;
        if (_stopRequested) break;
      }
      await _runNote();
    }
  }

  void _enterReview() {
    if (!mounted) return;
    setState(() {
      _step = _Step.review;
      _banner = null;
      _paused = false;
    });
    _live.value = null;
    _hold.value = 0;
  }

  /// Rehace un extremo desde la pantalla de confirmacion.
  Future<void> _retry({required bool low}) async {
    final side = low ? _lowNotes : _highNotes;
    setState(() {
      _stopRequested = false;
      _paused = false;
      _misses = 0;
      if (_easy) {
        side.clear();
      } else {
        // Se reintenta desde unas notas antes del extremo: lo confirmado
        // antes de esa nota se conserva.
        final from = _test.retryExtreme(low: low);
        side.removeWhere((n) => low ? n.midi <= from : n.midi >= from);
      }
    });
    if (_easy) {
      await _runEasyStep(low);
    } else {
      await _runGuided();
    }
    if (mounted) _enterReview();
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    if (!_paused) _resume?.complete();
  }

  void _requestStop() {
    setState(() => _stopRequested = true);
    if (_listenCompleter?.isCompleted == false) _listenCompleter!.complete(null);
    if (_easyDone?.isCompleted == false) _easyDone!.complete();
    if (_paused) _resume?.complete();
  }

  /// Modo facil: primero lo mas grave que te salga, despues lo mas agudo.
  Future<void> _runEasy() async {
    for (final low in [true, false]) {
      if (!mounted || _stopRequested) break;
      final notes = await _runEasyStep(low);
      if (!mounted) return;
      if (low && !_stopRequested) {
        setState(
          () => _banner = notes.isEmpty
              ? 'No se escuchó una nota sostenida. Vamos con la aguda'
              : '¡Listo! Ahora tu nota más aguda',
        );
        await Future.delayed(const Duration(milliseconds: 1400));
        if (mounted) setState(() => _banner = null);
      }
    }
  }

  Future<List<SungNote>> _runEasyStep(bool low) async {
    setState(() {
      _easyLow = low;
      _step = _Step.listening;
    });
    _easyBest.value = null;
    final notes = await _listenFree(lowest: low);
    if (mounted && notes.isNotEmpty) {
      setState(() => (low ? _lowNotes : _highNotes).addAll(notes));
    }
    return notes;
  }

  /// Borra lo escuchado en este paso (modo facil) y vuelve a empezar.
  void _easyRetry() {
    _easyDetector?.clear();
    _easyTimbres.clear();
    _easyBest.value = null;
    _hold.value = 0;
  }

  /// Timbre (armonicos) del ultimo tramo de audio, para clasificar el
  /// registro de la nota (pecho, mixta, cabeza).
  HarmonicProfile? _timbreNow(double midi) {
    if (_buffer.length < _windowSize) return null;
    final frame = Float32List.fromList(_buffer.sublist(_buffer.length - _windowSize));
    return _harmonics.analyzeFrame(frame, _mic.sampleRate, midiToHz(midi));
  }

  void _pushAudio(Float32List chunk) {
    _level.value = _micLevel(chunk);
    _buffer.addAll(chunk);
    if (_buffer.length > _windowSize * 2) _buffer.removeRange(0, _buffer.length - _windowSize);
  }

  _Live _liveOf(PitchReading r, {int? target}) {
    final nearest = r.midi.round();
    return _Live(
      nearest,
      target == null ? (r.midi - nearest) * 100 : (r.midi - target) * 100,
      hz: r.frequencyHz,
      noteCents: (r.midi - nearest) * 100,
    );
  }

  /// Escucha libre (modo facil) hasta que tocas LISTO (o 25 s). Solo cuentan
  /// las notas SOSTENIDAS (~0,5 s estables dentro de +-50 cents y con voz
  /// clara); la mas grave/aguda se muestra en vivo y se confirma.
  Future<List<SungNote>> _listenFree({required bool lowest}) async {
    _buffer.clear();
    _easyTimbres.clear();
    final done = Completer<void>();
    _easyDone = done;
    final tracker = LivePitchTracker.forVocalRange(sampleRate: _mic.sampleRate);
    final detector = SustainedNoteDetector(minHoldSeconds: _holdEasy, toleranceCents: _toleranceCents);
    _easyDetector = detector;
    var readingsInRun = 0;
    var lastRun = -1;

    await _mic.start();
    _sub = _mic.audioStream.listen((chunk) {
      _pushAudio(chunk);
      final readings = tracker.add(chunk);
      for (final reading in readings) {
        detector.add(reading);
        _live.value = _liveOf(reading);
        if (detector.runId != lastRun) {
          lastRun = detector.runId;
          readingsInRun = 0;
        }
        final timbres = _easyTimbres.putIfAbsent(detector.runId, () => []);
        if (++readingsInRun % 4 == 0 && timbres.length < 30) {
          final t = _timbreNow(reading.midi);
          if (t != null) timbres.add(t);
        }
      }
      if (tracker.current == null) _live.value = null;
      _hold.value = tracker.current == null ? 0 : detector.holdProgress;
      final best = lowest ? detector.lowest : detector.highest;
      if (best != null && best.midi != _easyBest.value) {
        _easyBest.value = best.midi;
        unawaited(_burst.forward(from: 0));
      }
    });

    await done.future.timeout(const Duration(seconds: 25), onTimeout: () {});
    await _sub?.cancel();
    _sub = null;
    await _mic.stop();
    _easyDone = null;
    _easyDetector = null;
    _level.value = 0;
    _live.value = null;
    _hold.value = 0;

    // Una nota por altura: la mejor afinada.
    final byMidi = <int, (HeldNote, SungNote)>{};
    for (final held in detector.finish()) {
      final note = SungNote(
        midi: held.midi,
        accuracy: held.accuracy,
        stability: held.stability,
        timbre: HarmonicProfile.aggregate(_easyTimbres[held.runId] ?? const []),
      );
      if ((byMidi[held.midi]?.$2.accuracy ?? -1) < note.accuracy) byMidi[held.midi] = (held, note);
    }
    for (final (held, _) in byMidi.values) {
      _heldByMidi[held.midi] = held;
    }
    return [for (final (_, note) in byMidi.values) note];
  }

  Future<void> _runNote() async {
    final target = _test.currentTargetMidi;
    final phaseBefore = _test.phase;

    setState(() => _step = _Step.reference);
    unawaited(_ripple.repeat());
    await _piano.play(target);
    await Future.delayed(const Duration(milliseconds: 1300));
    _ripple.stop();
    // El piano se corta antes de escuchar: su sonido no puede contar como voz.
    await _piano.stopAll();
    if (!mounted || _stopRequested) return;

    setState(() => _step = _Step.listening);
    unawaited(_listenRing.forward(from: 0));
    final held = await _listen(target);
    _listenRing.stop();
    if (!mounted) return;
    if (_stopRequested && held == null) return;

    if (held != null) {
      final note = SungNote(
        midi: target,
        accuracy: held.accuracy,
        stability: held.stability,
        timbre: HarmonicProfile.aggregate(_lastTimbres),
      );
      (phaseBefore == VocalRangeTestPhase.descending ? _lowNotes : _highNotes).add(note);
      _heldByMidi[target] = held;
      _misses = 0;
      setState(() => _step = _Step.hit);
      unawaited(_burst.forward(from: 0));
    } else {
      _misses++;
      setState(() => _step = _Step.miss);
      unawaited(_shake.forward(from: 0));
    }
    await Future.delayed(const Duration(milliseconds: 950));
    if (!mounted) return;

    _test.submitAttempt(matched: held != null);
    if (_test.phase != phaseBefore) {
      _misses = 0;
      if (_test.phase == VocalRangeTestPhase.ascending) {
        setState(() => _banner = '¡Llegaste a tu nota más grave! Ahora subimos');
        await Future.delayed(const Duration(milliseconds: 1600));
        if (mounted) setState(() => _banner = null);
      }
    }
  }

  var _lastTimbres = <HarmonicProfile>[];

  /// Escucha hasta que la nota objetivo se SOSTIENE afinada (+-50 cents)
  /// durante [_holdGuided]. Se ignoran los primeros 150 ms (eco del piano en
  /// la sala) y un tramo que se apaga como la cuerda del piano no cuenta.
  Future<HeldNote?> _listen(int target) async {
    _buffer.clear();
    final completer = Completer<HeldNote?>();
    _listenCompleter = completer;
    final tracker = LivePitchTracker.forVocalRange(sampleRate: _mic.sampleRate);
    final detector = SustainedNoteDetector(
      minHoldSeconds: _holdGuided,
      toleranceCents: _toleranceCents,
      referenceMidi: target,
      ignoreUntilSeconds: 0.15,
    );
    bool onTarget(HeldNote? n) => n != null && (n.medianMidi - target).abs() * 100 <= _toleranceCents;
    final timbres = <int, List<HarmonicProfile>>{};
    var count = 0;

    await _mic.start();
    _sub = _mic.audioStream.listen((chunk) {
      _pushAudio(chunk);
      for (final reading in tracker.add(chunk)) {
        final current = detector.add(reading);
        _live.value = _liveOf(reading, target: target);
        final center = detector.runCenterMidi;
        final near = center != null && (center - target).abs() * 100 <= _toleranceCents;
        _hold.value = near ? detector.holdProgress : 0;
        final list = timbres.putIfAbsent(detector.runId, () => []);
        if (near && ++count % 4 == 0 && list.length < 30) {
          final t = _timbreNow(reading.midi);
          if (t != null) list.add(t);
        }
        if (onTarget(current) && !completer.isCompleted) completer.complete(current);
      }
      if (tracker.current == null) {
        _live.value = null;
        _hold.value = 0;
      }
    });

    // Al agotarse el tiempo vale un tramo ya terminado que haya llegado a
    // sostenerse en la nota.
    var held = await completer.future.timeout(_listenFor, onTimeout: () => null);
    final finished = detector.finish();
    held ??= finished.where(onTarget).fold<HeldNote?>(
      null,
      (best, n) => best == null || n.durationSeconds > best.durationSeconds ? n : best,
    );
    _lastTimbres = held == null ? [] : (timbres[held.runId] ?? []);
    await _sub?.cancel();
    _sub = null;
    await _mic.stop();
    _listenCompleter = null;
    _level.value = 0;
    _live.value = null;
    _hold.value = 0;
    return held;
  }

  Future<void> _finish() async {
    // Graves leidos una octava abajo (microfono del celular): se corrigen.
    final all = fixSubharmonicOctaves(_notes);
    final notes = trustedNotes(all);
    if (notes.length < 2) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('Necesitamos al menos 2 notas para calcular tu rango. Probá de nuevo.'))),
      );
      return;
    }
    setState(() => _step = _Step.finishing);
    if (notes.length < all.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t('Descartamos {n} nota(s) poco clara(s) de los extremos para que el rango sea confiable.', {
              'n': all.length - notes.length,
            }),
          ),
        ),
      );
    }
    final student = widget.student;
    final singer = student == null ? await SingerInfoStore.load() : null;

    final midis = notes.map((n) => n.midi);
    final low = midis.reduce(math.min);
    final high = midis.reduce(math.max);
    final userId = widget.authService.currentUser!.id;
    double avg(Iterable<double> v) => v.reduce((a, b) => a + b) / v.length;
    final accuracy = avg(notes.map((n) => n.accuracy));
    final stability = avg(notes.map((n) => n.stability));

    final speech = widget.speech;
    final classification = classifyVoice(
      speakingF0Hz: speech?.medianFrequencyHz ?? speech?.meanFrequencyHz,
      formant1Hz: speech?.formant1Hz,
      formant2Hz: speech?.formant2Hz,
      speechTimbre: speech?.timbre,
      formantDispersionHz: speech?.formantDispersionHz,
      speechQuality: speech?.quality ?? 1,
      isMale: student != null ? student.isMale : singer?.isMale,
      age: singer?.age,
      voiceInconsistent: speech?.issues.contains(SpeechIssue.inconsistentVoice) ?? false,
      notes: notes,
    );

    final VocalRangeResult result;
    if (student != null) {
      // Voz de un alumno: a su carpeta, sin tocar la del usuario.
      if (!widget.guest) {
        await StudentsStore.addRecord(student, classification, low: low, high: high, accuracy: accuracy, stability: stability);
      }
      result = VocalRangeResult(
        id: 'student',
        userId: userId,
        lowestNoteMidi: low,
        highestNoteMidi: high,
        testedAt: DateTime.now(),
      );
      if (widget.guest) {
        if (!mounted) return;
        // Otra persona: tambien hace la sirena (passaggio) y la tesitura,
        // que es lo que mas precision da. Nada se guarda.
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => RegisterTestScreen(
              authService: widget.authService,
              repositories: widget.repositories,
              rangeNotes: notes,
              speech: speech,
              rangeResult: result,
              pitchAccuracy: accuracy,
              stability: stability,
              lowestHz: _heldByMidi[low]?.frequencyHz,
              highestHz: _heldByMidi[high]?.frequencyHz,
              guest: true,
              guestMale: student.isMale,
            ),
          ),
        );
        return;
      }
    } else {
      result = await widget.repositories.vocalRange.save(userId: userId, lowestNoteMidi: low, highestNoteMidi: high);
      // Si salta el paso final queda guardado este resultado.
      await VoiceProfileStore.save(classification);
      if (!mounted) return;
      // Paso final de "Descubrí tu voz": sirena (passaggio) y tesitura.
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => RegisterTestScreen(
            authService: widget.authService,
            repositories: widget.repositories,
            rangeNotes: notes,
            speech: speech,
            rangeResult: result,
            pitchAccuracy: accuracy,
            stability: stability,
            lowestHz: _heldByMidi[low]?.frequencyHz,
            highestHz: _heldByMidi[high]?.frequencyHz,
          ),
        ),
      );
      return;
    }

    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => VocalRangeResultScreen(
          result: result,
          classification: classification,
          pitchAccuracy: accuracy,
          stability: stability,
          lowestHz: _heldByMidi[low]?.frequencyHz,
          highestHz: _heldByMidi[high]?.frequencyHz,
          // Aca solo llega la prueba de un alumno (la propia sigue al paso final).
          title: student.name,
          onDone: (ctx) => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final midis = _notes.map((n) => n.midi);
    final low = midis.isEmpty ? null : midis.reduce(math.min);
    final high = midis.isEmpty ? null : midis.reduce(math.max);
    final descending = _test.phase == VocalRangeTestPhase.descending;

    return AuroraScaffold(
      title: t('Rango vocal'),
      eyebrow: t('Prueba'),
      trailing: _running && _step != _Step.review && _step != _Step.finishing
          ? _PhaseChip(descending: _easy ? _easyLow : descending)
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          if (!_running) ...[
            FadeSlideIn(
              child: _ModePicker(easy: _easy, onChanged: (easy) => setState(() => _easy = easy)),
            ),
            const SizedBox(height: AppSpacing.md),
            FadeSlideIn(
              delay: const Duration(milliseconds: 60),
              child: _IntroCard(key: ValueKey(_easy), easy: _easy),
            ),
          ] else if (_step == _Step.review || _step == _Step.finishing) ...[
            FadeSlideIn(
              child: _ReviewCard(
                low: low,
                high: high,
                lowHz: low == null ? null : _heldByMidi[low]?.frequencyHz,
                highHz: high == null ? null : _heldByMidi[high]?.frequencyHz,
                lowConfirmed: _lowNotes.isNotEmpty,
                highConfirmed: _highNotes.isNotEmpty,
                onRetry: _step == _Step.finishing ? null : (low) => _retry(low: low),
              ),
            ),
            if (low != null && high != null && high - low < minSungSpan) ...[
              const SizedBox(height: AppSpacing.md),
              FadeSlideIn(child: _ShortRangeWarning(span: high - low)),
            ] else if (low != null && _speechMidi != null && low > _speechMidi! + 1) ...[
              // Casi todos cantan mas grave de lo que hablan: si la nota mas
              // grave quedo arriba del tono al hablar, no se bajo del todo.
              const SizedBox(height: AppSpacing.md),
              FadeSlideIn(
                child: _ShortRangeWarning(
                  title: t('Tu nota más grave quedó por encima de tu voz al hablar'),
                  body: t('Casi todas las personas cantan más grave de lo que hablan: seguro podés bajar más. Tocá "Rehacer" en la más grave y bajá despacio hasta donde la voz todavía suene clara.'),
                ),
              ),
            ],
          ] else if (_easy) ...[
            _EasyStage(lowest: _easyLow, live: _live, best: _easyBest, burst: _burst),
            _HoldBar(hold: _hold, live: _live),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: _banner == null
                  ? const SizedBox(height: 8)
                  : Padding(
                      key: ValueKey(_banner),
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        t(_banner!),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(color: AppColors.aqua),
                      ),
                    ),
            ),
            VoiceWaveform(level: _level, height: 40, barCount: 24, active: _step == _Step.listening),
          ] else ...[
            _TargetStage(
              step: _step,
              targetMidi: _test.currentTargetMidi,
              misses: _misses,
              ripple: _ripple,
              listenRing: _listenRing,
              burst: _burst,
              shake: _shake,
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: _banner == null
                  ? const SizedBox(height: 8)
                  : Padding(
                      key: ValueKey(_banner),
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        t(_banner!),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(color: AppColors.aqua),
                      ),
                    ),
            ),
            ValueListenableBuilder<_Live?>(
              valueListenable: _live,
              builder: (context, live, _) =>
                  _LiveGuidance(live: live, listening: _step == _Step.listening, hold: _hold),
            ),
            const SizedBox(height: AppSpacing.md),
            VoiceWaveform(level: _level, height: 40, barCount: 24, active: _step == _Step.listening),
          ],
          const SizedBox(height: AppSpacing.lg),
          ListenableBuilder(
            listenable: Listenable.merge([_live, _easyBest]),
            builder: (context, _) {
              // En el modo facil la mejor nota de este paso ya cuenta en el rango.
              final best = _easy && _running && _step == _Step.listening ? _easyBest.value : null;
              final lo = [?low, ?best].fold<int?>(null, (a, b) => a == null || b < a ? b : a);
              final hi = [?high, ?best].fold<int?>(null, (a, b) => a == null || b > a ? b : a);
              return PianoKeyboard(
                startMidi: 36,
                endMidi: 84,
                height: lo == null ? 112 : 138,
                lowestMidi: lo,
                highestMidi: hi,
                targetMidi: !_easy && _running && _step != _Step.finishing && _step != _Step.review
                    ? _test.currentTargetMidi
                    : null,
                activeMidi: _live.value?.midi,
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          _ProgressSummary(notes: _notes.length, low: low, high: high),
          const SizedBox(height: AppSpacing.xl),
          if (!_running)
            FadeSlideIn(
              delay: const Duration(milliseconds: 120),
              child: GradientButton(label: t('EMPEZAR PRUEBA'), icon: Icons.mic, onPressed: _start),
            )
          else if (_step == _Step.finishing)
            const Center(child: CircularProgressIndicator())
          else if (_step == _Step.review)
            GradientButton(label: t('VER RESULTADO'), icon: Icons.check_circle, onPressed: _finish)
          else if (_easy)
            ValueListenableBuilder<int?>(
              valueListenable: _easyBest,
              builder: (context, best, _) => Column(
                children: [
                  GradientButton(
                    label: best == null
                        ? t('SOSTENÉ UNA NOTA…')
                        : (_easyLow ? t('LISTO, ES MI MÁS GRAVE') : t('LISTO, ES MI MÁS AGUDA')),
                    icon: Icons.check_circle,
                    onPressed: best == null ? null : () => _easyDone?.isCompleted == false ? _easyDone!.complete() : null,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: best == null || _stopRequested ? null : _easyRetry,
                        icon: const Icon(Icons.refresh, size: 18),
                        label: Text(t('Borrar y reintentar')),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      TextButton(onPressed: _stopRequested ? null : _requestStop, child: Text(t('Terminar'))),
                    ],
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _stopRequested ? null : _togglePause,
                    icon: _paused ? const Icon(Icons.play_arrow_rounded, size: 20) : const _PauseGlyph(),
                    label: Text(_paused ? t('Continuar') : t('Pausar')),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _stopRequested ? null : _requestStop,
                    icon: const Icon(Icons.stop, size: 20),
                    label: Text(t('Terminar')),
                  ),
                ),
              ],
            ),
          if (_paused && _running) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              t('Se pausa al terminar esta nota.'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// Icono de pausa dibujado (el de Material no esta en la fuente de iconos
/// de las versiones ya instaladas, y los parches OTA no la actualizan).
class _PauseGlyph extends StatelessWidget {
  const _PauseGlyph();

  @override
  Widget build(BuildContext context) {
    final color = IconTheme.of(context).color ?? AppColors.textPrimary;
    Widget bar() => Container(
      width: 4,
      height: 13,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
    );
    return SizedBox(
      width: 20,
      height: 20,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [bar(), const SizedBox(width: 4), bar()]),
    );
  }
}

class _PhaseChip extends StatelessWidget {
  const _PhaseChip({required this.descending});
  final bool descending;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      transitionBuilder: (child, a) => ScaleTransition(
        scale: a,
        child: FadeTransition(opacity: a, child: child),
      ),
      child: Container(
        key: ValueKey(descending),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          color: (descending ? AppColors.flat : AppColors.sharp).withValues(alpha: 0.14),
          border: Border.all(color: (descending ? AppColors.flat : AppColors.sharp).withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              descending ? Icons.arrow_downward : Icons.arrow_upward,
              size: 14,
              color: descending ? AppColors.flat : AppColors.sharp,
            ),
            const SizedBox(width: 4),
            Text(
              descending ? t('BAJANDO') : t('SUBIENDO'),
              style: AppTypography.mono(size: 9.5, color: descending ? AppColors.flat : AppColors.sharp),
            ),
          ],
        ),
      ),
    );
  }
}

/// Eleccion de modo: facil (cantas vos tus extremos) o dificil (piano).
class _ModePicker extends StatelessWidget {
  const _ModePicker({required this.easy, required this.onChanged});
  final bool easy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tile(bool value, String title, String text, IconData icon, Color accent) {
      final selected = easy == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(value),
          child: AnimatedContainer(
            duration: AppMotion.fast,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              gradient: selected ? LinearGradient(colors: [accent, Color.lerp(accent, Colors.white, 0.4)!]) : null,
              color: selected ? null : Colors.white.withValues(alpha: 0.08),
              boxShadow: selected
                  ? [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 22, spreadRadius: -6)]
                  : null,
            ),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.lg - 2),
                color: Color.alphaBlend(accent.withValues(alpha: selected ? 0.18 : 0.06), AppColors.card),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 18, color: accent),
                      const SizedBox(width: 6),
                      Text(t(title), style: AppTypography.mono(size: 11, color: Colors.white, letterSpacing: 2)),
                      const Spacer(),
                      if (selected) Icon(Icons.check_circle, size: 18, color: accent),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(t(text), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        tile(true, 'FÁCIL', 'Cantás vos tu nota más grave y tu más aguda.', Icons.mic, AppColors.aqua),
        const SizedBox(width: AppSpacing.md),
        tile(false, 'DIFÍCIL', 'Seguís el piano nota por nota. Más preciso.', Icons.music_note, AppColors.pink),
      ],
    );
  }
}

/// Modo facil: que nota estas cantando y la mas grave/aguda que llevas.
class _EasyStage extends StatelessWidget {
  const _EasyStage({required this.lowest, required this.live, required this.best, required this.burst});
  final bool lowest;
  final ValueNotifier<_Live?> live;
  final ValueNotifier<int?> best;
  final Animation<double> burst;

  @override
  Widget build(BuildContext context) {
    final accent = lowest ? AppColors.flat : AppColors.sharp;
    return RepaintBoundary(
      child: SizedBox(
        height: 300,
        child: Column(
          children: [
            Text(
              lowest ? t('CANTÁ TU NOTA MÁS GRAVE') : t('CANTÁ TU NOTA MÁS AGUDA'),
              style: AppTypography.mono(size: 11, color: accent, letterSpacing: 2.4),
            ),
            const SizedBox(height: 6),
            Text(
              lowest
                  ? t('Bajá de a poco con "aaa" hasta donde llegues cómodo y sostenela un segundo.')
                  : t('Subí de a poco hasta lo más agudo que te salga, sin gritar ni forzar.'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: burst,
                    builder: (context, _) =>
                        CustomPaint(size: const Size.square(200), painter: _BurstPainter(burst.value)),
                  ),
                  ValueListenableBuilder<_Live?>(
                    valueListenable: live,
                    builder: (context, l, _) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l == null ? '—' : midiToNoteName(l.midi),
                          style: AppTypography.statNumber(size: 64, color: Colors.white),
                        ),
                        Text(
                          l == null ? t('Esperando tu voz…') : t('estás cantando'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (l != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            '${l.hz.round()} Hz · ${l.noteCents >= 0 ? '+' : ''}${l.noteCents.round()} c',
                            style: AppTypography.mono(size: 10, color: AppColors.textSecondary),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ValueListenableBuilder<int?>(
              valueListenable: best,
              builder: (context, b, _) => AnimatedContainer(
                duration: AppMotion.fast,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  color: accent.withValues(alpha: b == null ? 0.06 : 0.16),
                  border: Border.all(color: accent.withValues(alpha: b == null ? 0.2 : 0.5)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(lowest ? Icons.arrow_downward : Icons.arrow_upward, size: 16, color: accent),
                    const SizedBox(width: 8),
                    Text(
                      b == null
                          ? t('Sostené una nota para guardarla')
                          : t(lowest ? 'Tu más grave: {n}' : 'Tu más aguda: {n}', {'n': midiToNoteName(b)}),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IntroCard extends StatelessWidget {
  const _IntroCard({super.key, required this.easy});
  final bool easy;

  @override
  Widget build(BuildContext context) {
    Widget step(int n, IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.gradientPrimary),
            child: Icon(icon, size: 17, color: const Color(0xFF06101A)),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(t(text), style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
    return PremiumCard(
      elevated: true,
      halo: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('CÓMO FUNCIONA'), style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary)),
          const SizedBox(height: AppSpacing.md),
          if (easy) ...[
            step(1, Icons.arrow_downward, 'Cantá con "aaa" lo más grave que te salga cómodo y sostenelo un segundo.'),
            step(2, Icons.arrow_upward, 'Después lo más agudo que puedas, sin gritar ni forzar.'),
            step(3, Icons.check_circle, 'Tocá LISTO en cada paso cuando ya no puedas ir más lejos.'),
          ] else ...[
            step(1, Icons.music_note, 'Escuchá la nota de referencia (la tecla que late en el piano).'),
            step(2, Icons.mic, 'Cantala con "a" o "u" y sostenela un segundo.'),
            step(3, Icons.graphic_eq, 'Bajamos hasta tu nota más grave y después subimos hasta la más aguda.'),
          ],
          Text(
            t(
              'Si una nota no sale, no la fuerces: la prueba sigue sola. Al final vas a ver tu tipo de voz, tu '
              'tesitura y tus registros.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Escenario central: nota objetivo con anillos segun la fase.
class _TargetStage extends StatelessWidget {
  const _TargetStage({
    required this.step,
    required this.targetMidi,
    required this.misses,
    required this.ripple,
    required this.listenRing,
    required this.burst,
    required this.shake,
  });

  final _Step step;
  final int targetMidi;
  final int misses;
  final Animation<double> ripple;
  final Animation<double> listenRing;
  final Animation<double> burst;
  final Animation<double> shake;

  @override
  Widget build(BuildContext context) {
    final (caption, color) = switch (step) {
      _Step.reference => (t('Escuchá la nota…'), AppColors.textSecondary),
      _Step.listening => (t('Cantala y sostenela'), AppColors.textPrimary),
      _Step.hit => (t('¡La alcanzaste!'), AppColors.aqua),
      _Step.miss => (t('No llegó · intento {n} de 2', {'n': misses}), AppColors.error),
      _ => ('', AppColors.textSecondary),
    };
    final noteColor = switch (step) {
      _Step.hit => AppColors.aqua,
      _Step.miss => AppColors.error,
      _ => AppColors.textPrimary,
    };

    return RepaintBoundary(
      child: SizedBox(
        height: 236,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (step == _Step.reference)
              AnimatedBuilder(
                animation: ripple,
                builder: (context, _) => Stack(
                  alignment: Alignment.center,
                  children: [for (var k = 0; k < 2; k++) _ripple((ripple.value + k * 0.5) % 1)],
                ),
              ),
            AnimatedBuilder(
              animation: listenRing,
              builder: (context, _) => CustomPaint(
                size: const Size.square(196),
                painter: _CountdownRing(
                  progress: step == _Step.listening ? listenRing.value : 0,
                  active: step == _Step.listening,
                ),
              ),
            ),
            if (step == _Step.hit)
              AnimatedBuilder(
                animation: burst,
                builder: (context, _) => CustomPaint(size: const Size.square(236), painter: _BurstPainter(burst.value)),
              ),
            AnimatedBuilder(
              animation: shake,
              builder: (context, child) {
                final t = shake.value;
                final dx = step == _Step.miss ? math.sin(t * math.pi * 6) * (1 - t) * 12 : 0.0;
                final scale = step == _Step.hit ? 1 + 0.12 * math.sin(burst.value * math.pi) : 1.0;
                return Transform.translate(
                  offset: Offset(dx, 0),
                  child: Transform.scale(scale: scale, child: child),
                );
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(a),
                        child: child,
                      ),
                    ),
                    child: Text(
                      midiToNoteName(targetMidi),
                      key: ValueKey(targetMidi),
                      style: AppTypography.statNumber(size: 64, color: noteColor),
                    ),
                  ),
                  const SizedBox(height: 6),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text(
                      caption,
                      key: ValueKey(caption),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: color),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ripple(double t) => Opacity(
    opacity: (1 - t) * 0.6,
    child: Transform.scale(
      scale: 0.7 + t * 0.7,
      child: Container(
        width: 196,
        height: 196,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.violet, width: 2),
        ),
      ),
    ),
  );
}

class _CountdownRing extends CustomPainter {
  _CountdownRing({required this.progress, required this.active});
  final double progress;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = size.width / 2 - 4;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = AppColors.outline,
    );
    if (!active) return;
    final sweep = 2 * math.pi * (1 - progress);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..shader = const SweepGradient(
          colors: [AppColors.violet, AppColors.blue, AppColors.aqua, AppColors.violet],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  @override
  bool shouldRepaint(covariant _CountdownRing old) => old.progress != progress || old.active != active;
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final eased = Curves.easeOutCubic.transform(t);
    final fade = (1 - t).clamp(0.0, 1.0);
    canvas.drawCircle(
      center,
      80 + eased * 40,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * fade
        ..color = AppColors.aqua.withValues(alpha: fade),
    );
    const n = 14;
    for (var i = 0; i < n; i++) {
      final a = i / n * 2 * math.pi;
      final r = 70 + eased * 48;
      final p = center + Offset(math.cos(a), math.sin(a)) * r;
      canvas.drawCircle(
        p,
        3.2 * fade + 0.5,
        Paint()..color = (i.isEven ? AppColors.aqua : AppColors.blue).withValues(alpha: fade),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) => old.t != t;
}

/// "Estas cantando: G3 · +35 c" + indicacion de hacia donde ir.
class _LiveGuidance extends StatelessWidget {
  const _LiveGuidance({required this.live, required this.listening, required this.hold});
  final _Live? live;
  final bool listening;
  final ValueListenable<double> hold;

  @override
  Widget build(BuildContext context) {
    final l = live;
    final (hint, color, icon) = l == null
        ? (listening ? t('Esperando tu voz…') : ' ', AppColors.textTertiary, Icons.graphic_eq)
        : l.cents.abs() <= 35
        ? (t('¡Justo!'), AppColors.aqua, Icons.check_circle)
        : l.cents < 0
        ? (t('Subí un poco'), AppColors.flat, Icons.arrow_upward)
        : (t('Bajá un poco'), AppColors.sharp, Icons.arrow_downward);
    return PremiumCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      child: Column(
        children: [
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('ESTÁS CANTANDO'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary)),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(l == null ? '—' : midiToNoteName(l.midi), style: AppTypography.statNumber(size: 28)),
                      const SizedBox(width: 6),
                      if (l != null)
                        Text(
                          '${l.cents >= 0 ? '+' : ''}${l.cents.round()} c',
                          style: AppTypography.mono(size: 10, color: AppColors.textSecondary),
                        ),
                    ],
                  ),
                ],
              ),
              const Spacer(),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  color: color.withValues(alpha: 0.14),
                  border: Border.all(color: color.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: color),
                    const SizedBox(width: 6),
                    Text(hint, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          TuningIndicator(centsOff: (l?.cents ?? 0).clamp(-50.0, 50.0)),
          const SizedBox(height: AppSpacing.sm),
          _HoldMeter(hold: hold),
        ],
      ),
    );
  }
}

/// Barra "SOSTENÉ": se llena mientras la nota se mantiene estable y se
/// confirma al completarse (un pico momentaneo no llega a llenarla).
class _HoldMeter extends StatelessWidget {
  const _HoldMeter({required this.hold});
  final ValueListenable<double> hold;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: hold,
      builder: (context, v, _) {
        final done = v >= 1;
        final color = done ? AppColors.aqua : AppColors.textTertiary;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(t('SOSTENÉ'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary)),
                const Spacer(),
                if (done) ...[
                  const Icon(Icons.check_circle, size: 14, color: AppColors.aqua),
                  const SizedBox(width: 4),
                ],
                Text(
                  done ? t('¡Nota confirmada!') : (v > 0 ? t('Mantenela estable…') : ' '),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: Stack(
                children: [
                  Container(height: 6, color: AppColors.outline),
                  AnimatedFractionallySizedBox(
                    duration: const Duration(milliseconds: 120),
                    widthFactor: v.clamp(0.0, 1.0),
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        gradient: done ? null : AppColors.gradientPrimary,
                        color: done ? AppColors.aqua : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Modo facil: afinacion de la nota que se canta + barra de sostener.
class _HoldBar extends StatelessWidget {
  const _HoldBar({required this.hold, required this.live});
  final ValueListenable<double> hold;
  final ValueListenable<_Live?> live;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      child: Column(
        children: [
          ValueListenableBuilder<_Live?>(
            valueListenable: live,
            builder: (context, l, _) => TuningIndicator(centsOff: (l?.noteCents ?? 0).clamp(-50.0, 50.0)),
          ),
          const SizedBox(height: AppSpacing.sm),
          _HoldMeter(hold: hold),
        ],
      ),
    );
  }
}

/// Confirmacion de los dos extremos, con opcion de rehacer cada uno.
class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.low,
    required this.high,
    required this.lowHz,
    required this.highHz,
    required this.lowConfirmed,
    required this.highConfirmed,
    required this.onRetry,
  });
  final int? low;
  final int? high;
  final double? lowHz;
  final double? highHz;
  final bool lowConfirmed;
  final bool highConfirmed;
  final void Function(bool low)? onRetry;

  @override
  Widget build(BuildContext context) {
    Widget row(bool isLow) {
      final midi = isLow ? low : high;
      final hz = isLow ? lowHz : highHz;
      final ok = (isLow ? lowConfirmed : highConfirmed) && midi != null;
      final accent = isLow ? AppColors.flat : AppColors.sharp;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            Icon(isLow ? Icons.arrow_downward : Icons.arrow_upward, size: 18, color: accent),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isLow ? t('MÁS GRAVE') : t('MÁS AGUDA'),
                    style: AppTypography.mono(size: 9, color: AppColors.textTertiary),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        ok ? midiToNoteName(midi) : '—',
                        style: AppTypography.statNumber(size: 26, color: ok ? Colors.white : AppColors.textTertiary),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          ok ? '${(hz ?? midiToHz(midi.toDouble())).round()} Hz' : t('Sin nota sostenida'),
                          style: AppTypography.mono(size: 10, color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (ok) const Icon(Icons.check_circle, size: 20, color: AppColors.aqua),
            const SizedBox(width: AppSpacing.sm),
            TextButton.icon(
              onPressed: onRetry == null ? null : () => onRetry!(isLow),
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(t('Rehacer')),
            ),
          ],
        ),
      );
    }

    return PremiumCard(
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('CONFIRMÁ TUS EXTREMOS'), style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary)),
          const SizedBox(height: AppSpacing.sm),
          row(true),
          const Divider(height: 1),
          row(false),
          const SizedBox(height: AppSpacing.sm),
          Text(
            t('Si algún extremo no te convence, rehacelo antes de ver el resultado.'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// El rango salio de muy pocas notas: asi no se puede saber el tipo de voz.
class _ShortRangeWarning extends StatelessWidget {
  const _ShortRangeWarning({this.span = 0, this.title, this.body});
  final int span;
  final String? title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title ?? t('Tu rango salió de solo {n} semitonos', {'n': span}),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(color: AppColors.warning),
          ),
          const SizedBox(height: 4),
          Text(
            body ??
                t('Casi todas las voces pasan de una octava (12 semitonos): con tan pocas notas no se puede saber tu tipo de voz y el resultado va a ser solo una estimación. Tocá "Rehacer" y bajá todo lo que puedas en el grave y subí todo lo que puedas en el agudo, sin gritar.'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ProgressSummary extends StatelessWidget {
  const _ProgressSummary({required this.notes, required this.low, required this.high});
  final int notes;
  final int? low;
  final int? high;

  @override
  Widget build(BuildContext context) {
    Widget item(String label, String value, Color color) => Expanded(
      child: Column(
        children: [
          Text(t(label), style: AppTypography.mono(size: 8.5, color: AppColors.textTertiary)),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Text(
              value,
              key: ValueKey(value),
              style: AppTypography.statNumber(size: 22, color: color),
            ),
          ),
        ],
      ),
    );
    return Row(
      children: [
        item('MÁS GRAVE', low == null ? '—' : midiToNoteName(low!), AppColors.flat),
        item('NOTAS', '$notes', AppColors.textPrimary),
        item('MÁS AGUDA', high == null ? '—' : midiToNoteName(high!), AppColors.sharp),
      ],
    );
  }
}

double _micLevel(List<double> samples) {
  if (samples.isEmpty) return 0;
  var sumSquares = 0.0;
  for (final s in samples) {
    sumSquares += s * s;
  }
  final rms = math.sqrt(sumSquares / samples.length);
  return (math.sqrt(rms) * 2.6).clamp(0.0, 1.0);
}
