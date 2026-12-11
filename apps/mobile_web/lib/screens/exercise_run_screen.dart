import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/academy_log.dart';
import '../services/ad_service.dart';
import '../services/app_repositories.dart';
import '../l10n/l10n.dart';
import '../services/auth_service.dart';
import '../services/exercise_feedback.dart';
import '../services/exercise_library.dart';
import '../services/melody_session.dart';
import '../services/microphone_access.dart';
import '../services/piano_player.dart';
import '../services/record_microphone_manager.dart';
import '../services/technique_academy.dart';
import '../services/technique_analysis.dart';
import '../services/technique_progress_store.dart';
import '../widgets/pitch_curve_chart.dart';
import '../widgets/technique_report_card.dart';
import '../services/voice_profile_store.dart';
import '../widgets/melody_lane.dart';
import 'exercise_result_screen.dart';

const _judgementColor = {
  NoteJudgement.correct: AppColors.success,
  NoteJudgement.sharp: AppColors.sharp,
  NoteJudgement.flat: AppColors.flat,
  NoteJudgement.missed: AppColors.error,
};

/// Color de "escuchá" (luz de luna) y de "ahora vos" (dorado).
const _guideColor = Color(0xFF8FB8FF);
const _turnColor = Color(0xFFFFC46B);

/// Ejercicio en pista de melodia, como un video de calentamiento: todo es
/// una linea de tiempo continua; la bolita queda fija a un tercio de la
/// pantalla y las notas vienen hacia ella. Cada par de vueltas es "cantá
/// conmigo" (suena el piano, no se puntua) y "tu turno" (solo tu voz, se
/// puntua nota por nota); cada par sube medio tono y cambia de vocal.
class ExerciseRunScreen extends StatefulWidget {
  const ExerciseRunScreen({
    super.key,
    required this.exercise,
    required this.authService,
    required this.repositories,
    this.queue = const [],
    this.speed,
  });

  final Exercise exercise;

  /// Velocidad inicial (0.7 lento - 1.25 rapido). null: en la academia, la
  /// que corresponde a tu progreso; si no, normal.
  final double? speed;

  /// Ejercicios que siguen (rutina): al terminar se ofrece el proximo.
  final List<Exercise> queue;
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<ExerciseRunScreen> createState() => _ExerciseRunScreenState();
}

class _ExerciseRunScreenState extends State<ExerciseRunScreen> with TickerProviderStateMixin {
  late final _basePattern = ExercisePattern.fromJson(widget.exercise.targetPattern);

  /// Tecnica de la academia (si el ejercicio es de la academia).
  late final _tech = TechniqueAcademy.lookup(widget.exercise.slug);
  late double _speed = widget.speed ?? 1.0;
  bool _paused = false;

  /// Lo elige el usuario: true = el piano sigue sonando en tu turno (cantas
  /// encima); false = en tu turno solo se escucha tu voz.
  bool _turnPiano = true;
  static const _turnPianoKey = 'turn_piano_v2';
  static const _turnVolume = 0.6, _guideVolume = 0.85;

  /// Volumen (RMS) con que el microfono oye el piano solo, medido en las
  /// vueltas "Escuchá" (cuando no cantas). En tu turno, lo que no supera
  /// claramente ese nivel es el piano y no cuenta como tu voz.
  final _bleed = <double>[];
  double get _pianoGate {
    if (!_turnPiano || _bleed.length < 8) return 0;
    final s = List.of(_bleed)..sort();
    return s[(s.length * 0.25).floor()] * (_turnVolume / _guideVolume) * 2.0;
  }

  final _nextNote = ValueNotifier<int?>(null);

  /// Efectos en vivo: al terminar cada nota de tu turno se muestra si
  /// acertaste (solo visual; el puntaje oficial sale al final de la vuelta).
  final _fx = <_NoteFx>[];
  final _combo = ValueNotifier<int>(0);
  int _nextEval = 0;

  /// Voz cruda (sin plegar a la octava) y volumen, para medir la tecnica.
  final _raw = <VoicePoint>[];
  final _levels = <LevelPoint>[];

  ExercisePattern _scaled(int transpose) => ExercisePattern(
    notes: [for (final n in _basePattern.notes) n + transpose],
    noteDuration: Duration(milliseconds: (_basePattern.noteDuration.inMilliseconds / _speed).round()),
  );

  /// Patron transportado a la voz del usuario (ver [_autoTranspose]).
  late ExercisePattern _pattern = _scaled(0);
  int _transpose = 0;
  bool _autoKey = false;
  final _engine = PitchExerciseEngine(inTuneCentsThreshold: 35, closeCentsThreshold: 90);
  final _piano = PianoPlayer();
  late final _mic = RecordMicrophoneManager();
  final _adService = AdService();

  final _level = ValueNotifier<double>(0);
  final _liveMidi = ValueNotifier<double?>(null);
  final _currentNote = ValueNotifier<int?>(null);
  final _lane = MelodyLaneState();

  final _results = <NoteAttemptResult>[];
  late MelodySession _session = _buildSession();
  int _roundIndex = 0;
  bool _running = false;
  bool _finishing = false;
  bool _banner = false;
  bool _breathing = false;
  int _countIn = 0;
  DateTime? _startedAt;
  bool _isPro = false;

  StreamSubscription<Float32List>? _micSub;
  late final _tracker = LivePitchTracker.forNotes(
    [..._pattern.notes, _pattern.notes.reduce(math.max) + 4],
    sampleRate: _mic.sampleRate,
  );

  // Reloj del ejercicio.
  final _clock = Stopwatch();
  late final Ticker _ticker = createTicker(_onTick);
  int _lastSeg = -1;
  final _judgedRounds = <int>{};
  final _cued = <int>{};

  int get _keyboardStart => (((_pattern.notes.reduce(math.min) - 3) ~/ 12) * 12).clamp(24, 96);
  int get _keyboardEnd => math.max(_keyboardStart + 24, ((_pattern.notes.reduce(math.max) + 18) ~/ 12) * 12);

  MelodySession _buildSession() =>
      MelodySession(buildMelodyRounds(_pattern.notes, _pattern.noteDuration.inMilliseconds));

  @override
  void initState() {
    super.initState();
    PianoPlayer.preload(_pattern.notes);
    _lane.setSession(_session);
    _autoTranspose();
    SharedPreferences.getInstance().then((p) {
      final v = p.getBool(_turnPianoKey);
      if (v != null && mounted && !_running) setState(() => _turnPiano = v);
    }).catchError((_) {});
    final tech = _tech;
    if (widget.speed == null && tech != null) {
      TechniqueProgressStore.of(tech.$1.id).then((p) {
        if (!mounted || _running || p.speed == _speed) return;
        setState(() => _speed = p.speed);
        _setTranspose(_transpose);
      });
    }
  }

  /// Lleva el ejercicio a la zona comoda de tu voz: tu tesitura si hiciste
  /// la prueba de rango; si no, la tipica de tu tipo de voz.
  Future<void> _autoTranspose() async {
    final profile = await VoiceProfileStore.load();
    if (profile == null || !mounted || _running) return;
    final low = profile.tessituraLow;
    final high = profile.tessituraHigh;
    final center = low != null && high != null
        ? (low + high) / 2
        : switch (profile.family) {
            VoiceType.bajo => 50.0,
            VoiceType.baritono => 53.0,
            VoiceType.tenor => 57.0,
            VoiceType.contralto => 62.0,
            VoiceType.mezzosoprano => 65.0,
            VoiceType.soprano => 69.0,
          };
    final notes = _basePattern.notes;
    final exerciseCenter = (notes.reduce(math.min) + notes.reduce(math.max)) / 2;
    _autoKey = true;
    // El ejercicio sube hasta 2 semitonos: se arranca un poco mas abajo.
    _setTranspose((center - exerciseCenter).round() - 1 + (_tech?.$1.bias ?? 0));
  }

  void _setTranspose(int value) {
    setState(() {
      _transpose = value.clamp(-14, 12);
      _pattern = _scaled(_transpose);
      _session = _buildSession();
    });
    _lane.setSession(_session);
    PianoPlayer.preload([..._pattern.notes, for (final n in _pattern.notes) ...[n + 1, n + 2]]);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _micSub?.cancel();
    _mic.dispose();
    _piano.dispose();
    _level.dispose();
    _liveMidi.dispose();
    _currentNote.dispose();
    _nextNote.dispose();
    _combo.dispose();
    _lane.dispose();
    super.dispose();
  }

  void _onAudio(Float32List chunk) {
    _level.value = _rmsLevel(chunk);
    var sq = 0.0;
    for (final x in chunk) {
      sq += x * x;
    }
    final rms = chunk.isEmpty ? 0.0 : math.sqrt(sq / chunk.length);
    final readings = _tracker.add(chunk);
    final current = _tracker.current;
    final target = _currentNote.value ?? _pattern.notes.first;
    final now = _clock.elapsedMicroseconds / 1000;
    final running = _clock.isRunning;
    final guided = running && _session.rounds[_session.roundAt(now)].guided;
    // En tu turno con el piano sonando: si el sonido no supera claramente el
    // nivel del piano solo, es el piano (no tu voz).
    final pianoOnly = running && !guided && rms < _pianoGate;
    _liveMidi.value = current == null || pianoOnly ? null : NoteJudge.foldToTarget(current, target);
    if (!running) return;
    if (guided) {
      // Mientras suena la guia (y no cantas) se aprende cuanto piano oye el microfono.
      final seg = _session.segmentAt(now - voiceLatencyMs);
      if (seg != null && now - voiceLatencyMs - _session.segments[seg].start > 120 && _bleed.length < 600) _bleed.add(rms);
      return;
    }
    if (readings.isEmpty || pianoOnly) return;
    // Las lecturas del bloque se reparten hacia atras en el tiempo.
    final hopMs = 1000 / _tracker.readingsPerSecond;
    _levels.add((now, rms));
    for (var k = 0; k < readings.length; k++) {
      final t = now - (readings.length - 1 - k) * hopMs;
      _raw.add((t, readings[k].midi));
      _lane.addVoice(t, NoteJudge.foldToTarget(readings[k].midi, target));
    }
  }

  void _onTick(Duration _) {
    final session = _session;
    final ms = _clock.elapsedMicroseconds / 1000;
    _lane.tick(ms);
    _liveJudge(ms);

    final seg = session.segmentAt(ms);
    if (seg != null && seg != _lastSeg) {
      _lastSeg = seg;
      final sg = session.segments[seg];
      _currentNote.value = sg.midi;
      _nextNote.value = seg + 1 < session.segments.length && session.segments[seg + 1].round == sg.round ? session.segments[seg + 1].midi : null;
      if (session.rounds[sg.round].guided) {
        unawaited(_piano.play(sg.midi, volume: 0.85, stopAfter: Duration(milliseconds: (sg.end - sg.start).round())));
      } else if (_turnPiano) {
        // Tu turno con piano: suena la nota entera y cantas encima.
        unawaited(_piano.play(sg.midi, volume: _turnVolume, stopAfter: Duration(milliseconds: (sg.end - sg.start).round())));
      }
      // Armonizacion: el piano toca la melodia (bajito) mientras haces la segunda voz.
      final acc = _tech?.$3.accompany;
      if (acc != null && sg.index < acc.length) {
        final steps = _tech!.$3.steps;
        unawaited(
          _piano.play(
            sg.midi - steps[sg.index] + acc[sg.index],
            volume: 0.4,
            stopAfter: Duration(milliseconds: (sg.end - sg.start).round()),
          ),
        );
      }
    }

    final r = session.roundAt(ms);
    final breathing = session.inGapBefore(r, ms);
    final banner = breathing;
    if (r != _roundIndex || banner != _banner || breathing != _breathing) {
      setState(() {
        _roundIndex = r;
        _banner = banner;
        _breathing = breathing;
      });
    }
    // En la respiracion antes de "tu turno", la nota de entrada (bajito).
    if (banner && !session.rounds[r].guided && !_cued.contains(r) && session.roundStarts[r] - ms < 800) {
      _cued.add(r);
      unawaited(_piano.play(session.rounds[r].notes.first, volume: 0.5, stopAfter: const Duration(milliseconds: 600)));
    }

    // Cada vuelta "tu turno" se juzga apenas termina.
    for (var k = 0; k < session.rounds.length; k++) {
      if (session.rounds[k].guided || _judgedRounds.contains(k)) continue;
      if (ms < session.roundEnds[k] + voiceLatencyMs + 60) continue;
      _judgedRounds.add(k);
      final judged = session.judgeRound(k, List.of(_lane.trace), _engine);
      _results.addAll(judged);
      final idx = [
        for (var i = 0; i < session.segments.length; i++)
          if (session.segments[i].round == k) i,
      ];
      _lane.markJudged({for (var j = 0; j < idx.length; j++) idx[j]: _judgementColor[judged[j].judgement]!});
    }

    if (ms >= session.totalMs) {
      _ticker.stop();
      _clock.stop();
      unawaited(_finish());
    }
  }

  /// Juzga en vivo cada nota de tu turno apenas termina (para el efecto).
  void _liveJudge(double ms) {
    final segs = _session.segments;
    while (_nextEval < segs.length && ms >= segs[_nextEval].end + voiceLatencyMs + 40) {
      final s = segs[_nextEval++];
      if (_session.rounds[s.round].guided) continue;
      final from = s.start + (s.end - s.start) * 0.3 + voiceLatencyMs, to = s.end + voiceLatencyMs;
      final v = [
        for (final (t, m) in _lane.trace)
          if (t >= from && t <= to) NoteJudge.foldToTarget(m, s.midi),
      ]..sort();
      final String label;
      final Color color;
      var perfect = false;
      if (v.length < 4) {
        label = t('NO TE ESCUCHÉ');
        color = AppColors.error;
        _combo.value = 0;
      } else {
        final c = (v[v.length ~/ 2] - s.midi) * 100;
        if (c.abs() <= 35) {
          label = t('¡PERFECTO!');
          color = AppColors.success;
          perfect = true;
          _combo.value++;
        } else if (c.abs() <= 70) {
          label = t('¡BIEN!');
          color = AppColors.aqua;
          _combo.value++;
        } else {
          label = c < 0 ? t('MÁS ARRIBA ↑') : t('MÁS ABAJO ↓');
          color = c < 0 ? AppColors.flat : AppColors.sharp;
          _combo.value = 0;
        }
      }
      _fx.add(_NoteFx(label, color, ms, perfect, _nextEval));
      _fx.removeWhere((e) => ms - e.at > 1400);
    }
  }

  Future<void> _start() async {
    if (!await ensureMicrophoneAccess(context)) return;
    await _mic.start();
    _micSub = _mic.audioStream.listen(_onAudio);
    _startedAt = DateTime.now();
    unawaited(_adService.loadInterstitial());
    try {
      final entitlement = await widget.repositories.profile.fetchEntitlement(widget.authService.currentUser!.id);
      _isPro = entitlement.isPro;
    } catch (_) {
      _isPro = false;
    }
    if (!mounted) return;
    _session = _buildSession();
    _lane.setSession(_session);
    _currentNote.value = _session.segments.first.midi;
    _nextEval = 0;
    _fx.clear();
    _combo.value = 0;
    setState(() => _running = true);

    // Cuenta regresiva con la nota de partida.
    for (final c in [3, 2, 1]) {
      if (!mounted) return;
      setState(() => _countIn = c);
      if (c == 3) unawaited(_piano.play(_session.segments.first.midi, volume: 0.7));
      await Future.delayed(const Duration(milliseconds: 700));
    }
    if (!mounted) return;
    setState(() => _countIn = 0);
    _clock
      ..reset()
      ..start();
    _ticker.start();
  }

  void _pause() {
    if (!_running || _paused || _countIn > 0) return;
    _clock.stop();
    _ticker.stop();
    unawaited(_piano.stopAll());
    setState(() => _paused = true);
  }

  void _resume() {
    if (!_paused) return;
    setState(() => _paused = false);
    _clock.start();
    _ticker.start();
  }

  /// Empieza de nuevo el mismo ejercicio (misma velocidad).
  void _restart() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ExerciseRunScreen(
          exercise: widget.exercise,
          queue: widget.queue,
          speed: _speed,
          authService: widget.authService,
          repositories: widget.repositories,
        ),
      ),
    );
  }

  Future<void> _finish() async {
    if (_finishing || !mounted) return;
    setState(() => _finishing = true);
    await _micSub?.cancel();
    await _mic.stop();
    await _saveAndShowResult();
  }

  Future<void> _saveAndShowResult() async {
    final score = _engine.score(_results);
    final userId = widget.authService.currentUser!.id;
    final durationSeconds = DateTime.now().difference(_startedAt!).inSeconds;
    // Los ejercicios de la biblioteca de la app no existen en el servidor:
    // el resultado se muestra igual; si el guardado falla, no se traba.
    try {
      await widget.repositories.exercise.saveSession(
        userId: userId,
        exerciseId: widget.exercise.id,
        pitchAccuracy: score.pitchAccuracy,
        rhythmAccuracy: score.rhythmAccuracy,
        stability: score.stability,
        overallScore: score.overallScore,
        durationSeconds: durationSeconds,
      );
    } catch (_) {}

    // Academia: medir la tecnica y adaptar la proxima sesion.
    Widget? extra;
    final tech = _tech;
    if (tech != null) {
      final (technique, lvl, ex) = tech;
      final scored = [
        for (final s in _session.segments)
          if (!_session.rounds[s.round].guided) s,
      ];
      final previous = await AcademyLog.previousScore(technique.id);
      unawaited(
        AcademyLog.add(
          PracticeEntry(
            at: DateTime.now(),
            tech: technique.id,
            secs: durationSeconds,
            score: score.overallScore.round(),
            pitch: score.pitchAccuracy.round(),
            rhythm: score.rhythmAccuracy.round(),
          ),
        ),
      );
      final report = analyzeTechnique(
        tech: technique,
        exercise: ex,
        segments: scored,
        raw: _raw,
        levels: _levels,
        score: score,
      );
      final adapt = await TechniqueProgressStore.record(
        technique.id,
        lvl,
        score.overallScore.round(),
        goalMet: report.goalMet,
      );
      final next = await TechniqueProgressStore.of(technique.id);
      extra = TechniqueReportCard(
        tech: technique,
        report: report,
        feedback: melodyFeedback(scored, score, previous: previous),
        curve: scored.isEmpty ? null : PitchCurveChart(segments: scored, results: score.noteResults, voice: List.of(_raw)),
        adapt: adapt.message == null ? null : t(adapt.message!, {'nivel': t(levelNames[next.level])}),
      );
    }

    if (!_isPro) await _adService.showInterstitialIfReady();

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ExerciseResultScreen(
          score: score,
          xpEarned: xpForScore(score.overallScore),
          insights: exerciseInsights(score),
          extra: extra,
          retryScreen: (_) => ExerciseRunScreen(
            exercise: widget.exercise,
            queue: widget.queue,
            speed: _speed,
            authService: widget.authService,
            repositories: widget.repositories,
          ),
          nextScreen: widget.queue.isEmpty
              ? null
              : (_) => ExerciseRunScreen(
                  exercise: widget.queue.first,
                  queue: widget.queue.skip(1).toList(),
                  authService: widget.authService,
                  repositories: widget.repositories,
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final round = _session.rounds[_roundIndex];
    final turn = _running && !round.guided;
    final color = turn ? _turnColor : _guideColor;
    final info = _info;
    final newKey = _running && round.keyShift > 0 && round.guided;
    return AuroraScaffold(
      title: ExerciseLibrary.displayTitle(widget.exercise),
      eyebrow: t('Entrenamiento'),
      accent: color,
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
          child: Column(
            children: [
              _PhaseChip(running: _running, turn: turn, color: color),
              const SizedBox(height: AppSpacing.xs),
              _Header(round: round, roundIndex: _roundIndex, newKey: newKey, color: color),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: ValueListenableBuilder<double>(
                  valueListenable: _level,
                  builder: (context, lv, child) => AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    gradient: RadialGradient(
                      center: const Alignment(-0.4, 0),
                      radius: 1.3,
                      colors: [
                        Color.alphaBlend(color.withValues(alpha: 0.20), AppColors.bgSecondary),
                        Color.alphaBlend(color.withValues(alpha: 0.06), AppColors.bgPrimary),
                      ],
                    ),
                    // El borde se enciende con tu voz.
                    border: Border.all(color: Color.lerp(color, Colors.white, 0.3 * lv)!.withValues(alpha: 0.3 + 0.5 * lv)),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.22 + 0.4 * lv),
                        blurRadius: 34 + 26 * lv,
                        spreadRadius: 5 * lv,
                      ),
                    ],
                  ),
                  child: child,
                  ),
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
                          child: MelodyLane(state: _lane, color: color, showVoice: turn),
                        ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: _TurnBanner(
                            visible: _banner && _countIn == 0,
                            listen: round.guided,
                            big: _roundIndex <= _session.firstTurn,
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: IgnorePointer(child: CustomPaint(painter: _FxPainter(_fx, _lane))),
                      ),
                      Positioned(
                        top: 10,
                        left: 44,
                        child: IgnorePointer(child: _ComboBadge(combo: _combo)),
                      ),
                      if (_running && _countIn == 0)
                        Positioned(
                          top: 10,
                          right: 10,
                          child: IgnorePointer(child: _NowNote(current: _currentNote, next: _nextNote, color: color, turn: turn)),
                        ),
                      Positioned.fill(child: IgnorePointer(child: _CountIn(value: _countIn, color: color))),
                      if (!_running) const Positioned.fill(child: IgnorePointer(child: _HowItWorks())),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _SessionProgress(state: _lane, session: _session, color: color),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 28,
                child: !_running
                    ? Text(
                        info != null ? t(info.steps.first) : t('Escuchá y cantá con la guía. Después te toca solo.'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      )
                    : _countIn > 0
                    ? _Cue(text: t('Preparate: primero escuchá la melodía'), color: color)
                    : round.guided
                    ? _Cue(text: t('Escuchá en «{v}»… después la repetís vos', {'v': round.vowel}), color: color)
                    : _breathing
                    ? _Cue(text: t('Respirá… ahora repetila vos en «{v}»', {'v': round.vowel}), color: color)
                    : _TuningHint(live: _liveMidi, target: _currentNote, turn: turn),
              ),
              const SizedBox(height: AppSpacing.xs),
              // El teclado aparece al empezar (antes no hace falta y deja mas lugar).
              if (_running)
              Container(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
                decoration: BoxDecoration(
                  color: AppColors.card.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: color.withValues(alpha: 0.25)),
                ),
                child: ValueListenableBuilder<int?>(
                  valueListenable: _currentNote,
                  builder: (context, note, _) => ValueListenableBuilder<double?>(
                    valueListenable: _liveMidi,
                    builder: (context, live, _) => PianoKeyboard(
                      startMidi: _keyboardStart,
                      endMidi: _keyboardEnd,
                      targetMidi: _running ? note : null,
                      activeMidi: turn && live != null ? live.round() : null,
                      showRangeMarkers: false,
                      height: 88,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (!_running) ...[
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _ExerciseKeyControl(
                      transpose: _transpose,
                      auto: _autoKey,
                      onChanged: (v) {
                        _autoKey = false;
                        _setTranspose(v);
                        unawaited(_piano.play(_pattern.notes.first, volume: 0.7));
                      },
                    ),
                    _SpeedControl(
                      speed: _speed,
                      onChanged: (v) {
                        setState(() => _speed = v);
                        _setTranspose(_transpose);
                      },
                    ),

                    if (info != null)
                      IconButton(
                        onPressed: _showHowTo,
                        tooltip: t('Cómo hacerlo'),
                        icon: const Icon(Icons.help_outline, color: AppColors.aqua),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                _TurnPianoChoice(
                  value: _turnPiano,
                  onChanged: (v) {
                    setState(() => _turnPiano = v);
                    SharedPreferences.getInstance().then((p) => p.setBool(_turnPianoKey, v)).catchError((_) => true);
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              SizedBox(
                height: 54,
                child: !_running
                    ? GradientButton(label: t('EMPEZAR EJERCICIO'), icon: Icons.play_arrow_rounded, onPressed: _start)
                    : _finishing
                    ? Center(child: Text(t('Calculando resultado...'), style: Theme.of(context).textTheme.titleMedium))
                    : _paused
                    ? Row(
                        children: [
                          Expanded(
                            child: GradientButton(label: t('CONTINUAR'), icon: Icons.play_arrow_rounded, onPressed: _resume),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          IconButton.filledTonal(
                            onPressed: _restart,
                            tooltip: t('Repetir desde el principio'),
                            icon: const Icon(Icons.refresh),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(child: VoiceWaveform(level: _level, height: 38, barCount: 26)),
                          IconButton(
                            onPressed: _countIn > 0 ? null : _pause,
                            tooltip: t('Pausar'),
                            icon: const _PauseGlyph(),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  late final ExerciseInfo? _info = ExerciseLibrary.info(widget.exercise);

  /// Objetivo, nivel y pasos del ejercicio de tecnica.
  void _showHowTo() {
    final info = _info;
    if (info == null) return;
    final text = Theme.of(context).textTheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bgSecondary,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${t(info.focus)} · ${ExerciseLibrary.levelLabel(ExerciseLibrary.levelOf(widget.exercise))}'
                    .toUpperCase(),
                style: AppTypography.mono(size: 10, color: AppColors.aqua, letterSpacing: 2),
              ),
              const SizedBox(height: 6),
              GradientTitle(
                ExerciseLibrary.displayTitle(widget.exercise),
                accent: AppColors.aqua,
                maxLines: 2,
                style: text.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(t('Objetivo').toUpperCase(), style: AppTypography.mono(size: 10, color: AppColors.textSecondary)),
              const SizedBox(height: 4),
              Text(t(info.goal), style: text.bodyMedium),
              const SizedBox(height: AppSpacing.md),
              Text(t('Cómo hacerlo').toUpperCase(), style: AppTypography.mono(size: 10, color: AppColors.textSecondary)),
              const SizedBox(height: 4),
              for (final step in info.steps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('→ ${t(step)}', style: text.bodyMedium),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icono de pausa dibujado (el de Material no viene en la version instalada).
class _PauseGlyph extends StatelessWidget {
  const _PauseGlyph();

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.textSecondary, width: 2)),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 2; i++) ...[
          if (i == 1) const SizedBox(width: 4),
          Container(width: 3.5, height: 12, decoration: BoxDecoration(color: AppColors.textSecondary, borderRadius: BorderRadius.circular(2))),
        ],
      ],
    ),
  );
}

/// Velocidad de practica: lento, normal o rapido.
class _SpeedControl extends StatelessWidget {
  const _SpeedControl({required this.speed, required this.onChanged});
  final double speed;
  final ValueChanged<double> onChanged;

  static const _steps = [0.5, 0.7, 0.85, 1.0, 1.15, 1.25];

  String get _label => speed < 0.6
      ? t('Muy lento')
      : speed < 0.8
      ? t('Lento')
      : speed < 0.95
      ? t('Un poco lento')
      : speed <= 1.05
      ? t('Normal')
      : t('Rápido');

  @override
  Widget build(BuildContext context) {
    final i = _steps.indexWhere((s) => (s - speed).abs() < 0.04);
    final idx = i < 0 ? _steps.indexOf(1.0) : i;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: t('Más lento'),
          onPressed: idx > 0 ? () => onChanged(_steps[idx - 1]) : null,
          icon: const Icon(Icons.arrow_downward, size: 20),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.bolt, size: 16, color: AppColors.textSecondary),
            Text(_label, style: AppTypography.mono(size: 9, color: AppColors.textSecondary)),
          ],
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: t('Más rápido'),
          onPressed: idx < _steps.length - 1 ? () => onChanged(_steps[idx + 1]) : null,
          icon: const Icon(Icons.arrow_upward, size: 20),
        ),
      ],
    );
  }
}

double _rmsLevel(List<double> samples) {
  if (samples.isEmpty) return 0;
  var sumSquares = 0.0;
  for (final s in samples) {
    sumSquares += s * s;
  }
  final rms = math.sqrt(sumSquares / samples.length);
  return (math.sqrt(rms) * 2.6).clamp(0.0, 1.0);
}

/// "● CANTÁ CONMIGO" / "● TU TURNO · SOLO VOS", con un punto que late.
class _PhaseChip extends StatelessWidget {
  const _PhaseChip({required this.running, required this.turn, required this.color});
  final bool running;
  final bool turn;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final label = !running ? t('LISTO PARA EMPEZAR') : (turn ? t('2 · AHORA VOS') : t('1 · ESCUCHÁ'));
    return Align(
      alignment: Alignment.centerLeft,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(-0.15, 0), end: Offset.zero).animate(a),
            child: child,
          ),
        ),
        child: Row(
          key: ValueKey(label),
          mainAxisSize: MainAxisSize.min,
          children: [
            _Pulse(color: color),
            const SizedBox(width: 6),
            Text(label, style: AppTypography.mono(size: 10, color: color, letterSpacing: 2)),
          ],
        ),
      ),
    );
  }
}

class _Pulse extends StatefulWidget {
  const _Pulse({required this.color});
  final Color color;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color,
          boxShadow: [
            BoxShadow(color: widget.color.withValues(alpha: 0.4 + 0.5 * _c.value), blurRadius: 4 + 8 * _c.value),
          ],
        ),
      ),
    );
  }
}

/// TONO a la izquierda, la vocal gigante al centro (con puntos de avance)
/// y "SUBE ½ TONO" latiendo a la derecha cuando cambia la tonalidad.
class _Header extends StatelessWidget {
  const _Header({required this.round, required this.roundIndex, required this.newKey, required this.color});
  final MelodyRound round;
  final int roundIndex;
  final bool newKey;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final vowelIndex = const ['A', 'E', 'U', 'I', 'O'].indexOf(round.vowel);
    return SizedBox(
      height: 70,
      child: Row(
        children: [
          SizedBox(
            width: 74,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(t('TONO'), style: AppTypography.mono(size: 8.5, color: AppColors.textTertiary, letterSpacing: 2)),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.5), end: Offset.zero).animate(a),
                      child: child,
                    ),
                  ),
                  child: Text(
                    solfegeName(round.notes.first),
                    key: ValueKey(round.notes.first),
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  t('CANTÁ EN LA VOCAL'),
                  style: AppTypography.mono(size: 8, color: AppColors.textTertiary, letterSpacing: 2),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 420),
                  transitionBuilder: (child, a) => ScaleTransition(
                    scale: Tween(begin: 1.8, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
                    child: FadeTransition(opacity: a, child: child),
                  ),
                  child: Text(
                    round.vowel,
                    key: ValueKey(round.vowel),
                    style: TextStyle(
                      fontSize: 38,
                      height: 1.0,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      shadows: [Shadow(color: color, blurRadius: 20), Shadow(color: color, blurRadius: 6)],
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var k = 0; k < 3; k++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 350),
                        margin: const EdgeInsets.symmetric(horizontal: 2.5),
                        width: k == vowelIndex ? 12 : 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: k == vowelIndex ? color : AppColors.outline,
                          borderRadius: BorderRadius.circular(3),
                          boxShadow: k == vowelIndex ? [BoxShadow(color: color, blurRadius: 6)] : null,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(
            width: 74,
            child: AnimatedSlide(
              offset: newKey ? Offset.zero : const Offset(0.3, 0),
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutBack,
              child: AnimatedOpacity(
                opacity: newKey ? 1 : 0,
                duration: const Duration(milliseconds: 300),
                child: _Throb(
                  active: newKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        t('SUBE'),
                        style: AppTypography.mono(size: 8.5, color: AppColors.textTertiary, letterSpacing: 2),
                      ),
                      Text(
                        t('½ TONO'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: color,
                          shadows: [Shadow(color: color, blurRadius: 12)],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Late suave mientras [active].
class _Throb extends StatefulWidget {
  const _Throb({required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<_Throb> createState() => _ThrobState();
}

class _ThrobState extends State<_Throb> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_Throb old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) _c.repeat(reverse: true);
    if (!widget.active && _c.isAnimating) _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: Tween(begin: 1.0, end: 1.12).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      alignment: Alignment.centerRight,
      child: widget.child,
    );
  }
}

/// "¡TU TURNO!" brillante en la respiracion antes de cada vuelta sin guia
/// (grande y con instrucciones la primera vez).
class _TurnBanner extends StatelessWidget {
  const _TurnBanner({required this.visible, required this.listen, required this.big});
  final bool visible;

  /// true = "ESCUCHÁ" (viene la guia); false = "¡AHORA VOS!".
  final bool listen;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 260),
      child: AnimatedScale(
        scale: visible ? 1 : 0.7,
        duration: const Duration(milliseconds: 480),
        curve: Curves.easeOutBack,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: big ? 0.5 : 0.25),
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(listen ? Icons.mic_none : Icons.mic, size: big ? 34 : 26, color: listen ? _guideColor : _turnColor),
              const SizedBox(height: 4),
              Text(
                listen ? t('ESCUCHÁ') : t('¡AHORA VOS!'),
                style: TextStyle(
                  fontSize: big ? 46 : 34,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  shadows: [
                    Shadow(color: listen ? _guideColor : _turnColor, blurRadius: 28),
                    Shadow(color: listen ? _guideColor : _turnColor, blurRadius: 8),
                  ],
                ),
              ),
              if (big) ...[
                const SizedBox(height: 4),
                Text(
                  listen ? t('NO CANTES TODAVÍA · PRESTÁ ATENCIÓN') : t('REPETÍ LO QUE ESCUCHASTE'),
                  style: AppTypography.mono(size: 11, color: Colors.white, letterSpacing: 2),
                ),
                const SizedBox(height: 2),
                Text(
                  listen ? t('LA ESTRELLA TE MUESTRA EL CAMINO') : t('SEGUÍ LA ESTRELLA'),
                  style: AppTypography.mono(size: 10, color: listen ? _guideColor : _turnColor, letterSpacing: 2),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: 90,
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(visible),
                    tween: Tween(begin: 0, end: visible ? 1 : 0),
                    duration: const Duration(milliseconds: 1600),
                    builder: (context, v, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: v,
                        minHeight: 3,
                        color: listen ? _guideColor : _turnColor,
                        backgroundColor: Colors.white.withValues(alpha: 0.15),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Antes de empezar: los dos pasos del ejercicio.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    Widget step(IconData icon, String n, String title, String text, Color c) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: c.withValues(alpha: 0.5)),
          boxShadow: [BoxShadow(color: c.withValues(alpha: 0.25), blurRadius: 18)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: c, size: 26),
            const SizedBox(height: 4),
            Text(n, style: AppTypography.mono(size: 9, color: c, letterSpacing: 2)),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white)),
            const SizedBox(height: 2),
            Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: FadeSlideIn(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              step(Icons.mic_none, t('PASO 1'), t('Escuchá'), t('El piano toca la melodía. No cantes todavía.'), _guideColor),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Icon(Icons.arrow_forward, color: Colors.white54, size: 18),
              ),
              step(Icons.mic, t('PASO 2'), t('Ahora vos'), t('Repetila siguiendo la estrella (con o sin piano, como elijas).'), _turnColor),
            ],
          ),
        ),
      ),
    );
  }
}

/// 3, 2, 1 gigante antes de arrancar.
class _CountIn extends StatelessWidget {
  const _CountIn({required this.value, required this.color});
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      transitionBuilder: (child, a) => ScaleTransition(
        scale: Tween(begin: 2.2, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
        child: FadeTransition(opacity: a, child: child),
      ),
      child: value == 0
          ? const SizedBox.shrink(key: ValueKey(0))
          : Center(
              key: ValueKey(value),
              child: Text(
                '$value',
                style: TextStyle(
                  fontSize: 92,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  shadows: [Shadow(color: color, blurRadius: 34), Shadow(color: color, blurRadius: 10)],
                ),
              ),
            ),
    );
  }
}

/// Barra de avance de todo el ejercicio, con las tonalidades marcadas
/// (como LA · LA♯ · SI en el video).
class _SessionProgress extends StatelessWidget {
  const _SessionProgress({required this.state, required this.session, required this.color});
  final MelodyLaneState state;
  final MelodySession session;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final marks = [
      for (var r = 0; r < session.rounds.length; r++)
        if (session.rounds[r].guided) (session.roundStarts[r] / session.totalMs, solfegeName(session.rounds[r].notes.first)),
    ];
    return SizedBox(
      height: 26,
      child: LayoutBuilder(
        builder: (context, c) => ListenableBuilder(
          listenable: state,
          builder: (context, _) {
            final v = (state.nowMs / session.totalMs).clamp(0.0, 1.0);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 4,
                  child: Container(
                    height: 3,
                    decoration: BoxDecoration(color: AppColors.outline, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 4,
                  width: c.maxWidth * v,
                  child: Container(
                    height: 3,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [color.withValues(alpha: 0.5), color]),
                      borderRadius: BorderRadius.circular(2),
                      boxShadow: [BoxShadow(color: color, blurRadius: 8)],
                    ),
                  ),
                ),
                for (final (pos, name) in marks) ...[
                  Positioned(
                    left: c.maxWidth * pos - 4,
                    top: 1.5,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: v >= pos ? color : AppColors.outline,
                        boxShadow: v >= pos ? [BoxShadow(color: color, blurRadius: 6)] : null,
                      ),
                    ),
                  ),
                  Positioned(
                    left: c.maxWidth * pos - 4,
                    top: 13,
                    child: Text(
                      name,
                      style: AppTypography.mono(size: 8.5, color: v >= pos ? color : AppColors.textTertiary),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Cue extends StatelessWidget {
  const _Cue({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      child: Text(
        text,
        key: ValueKey(text),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.mono(size: 11.5, color: color, letterSpacing: 1.2),
      ),
    );
  }
}

/// "Afinado" / "Subí un poco" / "Bajá un poco" mientras cantás.
class _TuningHint extends StatelessWidget {
  const _TuningHint({required this.live, required this.target, required this.turn});
  final ValueNotifier<double?> live;
  final ValueNotifier<int?> target;
  final bool turn;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double?>(
      valueListenable: live,
      builder: (context, midi, _) {
        final tgt = target.value;
        final cents = midi == null || tgt == null ? null : ((midi - tgt) * 100).clamp(-100.0, 100.0);
        final (text, color) = midi == null || tgt == null
            ? (turn ? t('Cantá siguiendo la bolita') : t('Cantá junto con el piano'), AppColors.textSecondary)
            : (midi - tgt).abs() <= 0.35
            ? (t('¡Afinado!'), AppColors.success)
            : midi < tgt
            ? (t('Subí un poco ↑'), AppColors.flat)
            : (t('Bajá un poco ↓'), AppColors.sharp);
        if (!turn) return _Cue(text: text, color: color);
        return Row(
          children: [
            Expanded(child: _Cue(text: text, color: color)),
            SizedBox(width: 120, height: 24, child: CustomPaint(painter: _TunerPainter(cents, color))),
          ],
        );
      },
    );
  }
}

class _ExerciseKeyControl extends StatelessWidget {
  const _ExerciseKeyControl({required this.transpose, required this.auto, required this.onChanged});

  final int transpose;
  final bool auto;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget button(String label, int delta) => InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => onChanged(transpose + delta),
      child: SizedBox(
        width: 40,
        height: 34,
        child: Center(
          child: Text(label, style: AppTypography.mono(size: 18, color: Colors.white, letterSpacing: 0)),
        ),
      ),
    );
    final value = transpose == 0 ? t('ORIGINAL') : t('TONO {n}', {'n': '${transpose > 0 ? '+' : ''}$transpose'});
    return Material(
      color: Colors.black.withValues(alpha: 0.3),
      shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.14))),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button('−', -1),
          SizedBox(
            width: 130,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(value, style: AppTypography.mono(size: 11, color: Colors.white, letterSpacing: 1.6)),
                if (auto)
                  Text(
                    t('AJUSTADO A TU VOZ'),
                    style: AppTypography.mono(size: 7.5, color: AppColors.aqua, letterSpacing: 1.2),
                  ),
              ],
            ),
          ),
          button('+', 1),
        ],
      ),
    );
  }
}

/// "AHORA: MI ↗ SOL": la nota que va y la que viene.
class _NowNote extends StatelessWidget {
  const _NowNote({required this.current, required this.next, required this.color, required this.turn});
  final ValueNotifier<int?> current;
  final ValueNotifier<int?> next;
  final Color color;
  final bool turn;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int?>(
    valueListenable: current,
    builder: (context, cur, _) => ValueListenableBuilder<int?>(
      valueListenable: next,
      builder: (context, nxt, _) {
        if (cur == null) return const SizedBox.shrink();
        final arrow = nxt == null ? '' : (nxt > cur ? '↗' : (nxt < cur ? '↘' : '→'));
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.6)),
            boxShadow: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 14)],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(turn ? t('CANTÁ') : t('SUENA'), style: AppTypography.mono(size: 8, color: color, letterSpacing: 2)),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    transitionBuilder: (child, a) => ScaleTransition(scale: Tween(begin: 1.4, end: 1.0).animate(a), child: FadeTransition(opacity: a, child: child)),
                    child: Text(
                      solfegeName(cur),
                      key: ValueKey(cur),
                      style: TextStyle(fontSize: 26, height: 1, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: color, blurRadius: 14)]),
                    ),
                  ),
                ],
              ),
              if (nxt != null) ...[
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text('$arrow ${solfegeName(nxt)}', style: AppTypography.mono(size: 12, color: Colors.white70)),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}

/// Afinador: aguja de -100 a +100 cents con la zona afinada en el centro.
class _TunerPainter extends CustomPainter {
  _TunerPainter(this.cents, this.color);
  final double? cents;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final track = RRect.fromRectAndRadius(Rect.fromLTWH(0, y - 3, size.width, 6), const Radius.circular(3));
    canvas.drawRRect(track, Paint()..color = Colors.white.withValues(alpha: 0.10));
    final zone = Rect.fromCenter(center: Offset(size.width / 2, y), width: size.width * 0.35, height: 6);
    canvas.drawRRect(RRect.fromRectAndRadius(zone, const Radius.circular(3)), Paint()..color = AppColors.success.withValues(alpha: 0.35));
    canvas.drawLine(Offset(size.width / 2, y - 8), Offset(size.width / 2, y + 8), Paint()
      ..color = Colors.white54
      ..strokeWidth = 1.2);
    final c = cents;
    if (c == null) return;
    final x = size.width / 2 + c / 100 * size.width / 2;
    canvas.drawCircle(Offset(x, y), 7, Paint()
      ..color = color.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    canvas.drawCircle(Offset(x, y), 5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TunerPainter o) => o.cents != cents || o.color != color;
}

/// Elegir si en tu turno el piano sigue sonando o se corta.
class _TurnPianoChoice extends StatelessWidget {
  const _TurnPianoChoice({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option(bool v, IconData icon, String title, String sub) {
      final on = value == v;
      final c = v ? _turnColor : AppColors.textSecondary;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(v),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              color: on ? c.withValues(alpha: 0.16) : Colors.black.withValues(alpha: 0.25),
              border: Border.all(color: on ? c.withValues(alpha: 0.8) : Colors.white.withValues(alpha: 0.12), width: on ? 1.5 : 1),
              boxShadow: on ? [BoxShadow(color: c.withValues(alpha: 0.25), blurRadius: 12)] : null,
            ),
            child: Row(
              children: [
                Icon(icon, size: 20, color: on ? c : AppColors.textTertiary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: on ? Colors.white : AppColors.textSecondary)),
                      Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTypography.mono(size: 8.5, color: AppColors.textTertiary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Text(t('EN TU TURNO'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 2)),
            const Spacer(),
            if (value)
              Flexible(
                child: Text(
                  t('Mejor con auriculares'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.mono(size: 8.5, color: AppColors.textTertiary),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            option(true, Icons.piano, t('Piano sonando'), t('cantás encima')),
            const SizedBox(width: 8),
            option(false, Icons.volume_off, t('Sin piano'), t('solo tu voz')),
          ],
        ),
      ],
    );
  }
}

class _NoteFx {
  const _NoteFx(this.label, this.color, this.at, this.perfect, this.seed);
  final String label;
  final Color color;
  final double at;
  final bool perfect;
  final int seed;
}

/// Etiqueta que salta y sube sobre la bolita, con estallido de particulas
/// y onda expansiva cuando la nota sale perfecta.
class _FxPainter extends CustomPainter {
  _FxPainter(this.fx, this.lane) : super(repaint: lane);
  final List<_NoteFx> fx;
  final MelodyLaneState lane;

  @override
  void paint(Canvas canvas, Size size) {
    final now = lane.nowMs;
    final x = 34 + (size.width - 34) * 0.30;
    final y0 = size.height * 0.30;
    for (final e in fx) {
      final p = ((now - e.at) / 1100).clamp(0.0, 1.0);
      if (p >= 1) continue;
      final fade = 1 - p * p;
      final c = Offset(x, y0);
      if (e.perfect) {
        // Onda expansiva.
        canvas.drawCircle(c, 12 + 70 * Curves.easeOutCubic.transform(p), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * (1 - p)
          ..color = e.color.withValues(alpha: 0.7 * fade));
        // Particulas.
        for (var i = 0; i < 18; i++) {
          final a = i * math.pi * 2 / 18 + e.seed * 0.7;
          final d = 14 + 80 * Curves.easeOutCubic.transform(p) * (0.7 + 0.3 * math.sin(i * 1.7 + e.seed));
          final o = c + Offset(math.cos(a) * d, math.sin(a) * d * 0.8);
          canvas.drawCircle(o, 3.2 * (1 - p) + 0.5, Paint()
            ..color = (i.isEven ? e.color : Colors.white).withValues(alpha: fade)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5));
        }
      }
      // Etiqueta.
      final pop = 0.6 + 0.55 * Curves.easeOutBack.transform(math.min(1.0, p * 5)) - 0.15 * p;
      final tp = TextPainter(
        text: TextSpan(
          text: e.label,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
            color: Colors.white.withValues(alpha: fade),
            shadows: [Shadow(color: e.color.withValues(alpha: fade), blurRadius: 18), Shadow(color: e.color.withValues(alpha: fade), blurRadius: 5)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(x, y0 - 34 - 46 * Curves.easeOutCubic.transform(p));
      canvas.scale(pop);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _FxPainter o) => true;
}

/// "RACHA ×5": notas seguidas bien cantadas (aparece desde 3).
class _ComboBadge extends StatelessWidget {
  const _ComboBadge({required this.combo});
  final ValueNotifier<int> combo;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: combo,
    builder: (context, n, _) => AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      transitionBuilder: (child, a) => ScaleTransition(scale: Tween(begin: 1.6, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: FadeTransition(opacity: a, child: child)),
      child: n < 3
          ? const SizedBox.shrink(key: ValueKey(0))
          : Container(
              key: ValueKey(n),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(colors: [const Color(0xFFFFB347), n >= 8 ? const Color(0xFFFF6BC9) : const Color(0xFFFFC46B)]),
                boxShadow: [BoxShadow(color: const Color(0xFFFFB347).withValues(alpha: 0.6), blurRadius: 14)],
              ),
              child: Text(t('RACHA ×{n}', {'n': n}), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Color(0xFF1A1033))),
            ),
    ),
  );
}
