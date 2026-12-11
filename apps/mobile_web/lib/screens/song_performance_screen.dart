import 'dart:async';
import '../l10n/l10n.dart';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:audio_engine/audio_engine.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/ad_service.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/karl_package.dart';
import '../services/local_song_store.dart';
import '../services/microphone_access.dart';
import '../services/piano_player.dart';
import '../services/pro_status.dart';
import '../services/record_microphone_manager.dart';
import '../services/screen_recorder.dart';
import '../services/voice_fx.dart';
import '../services/voice_profile_store.dart';
import '../widgets/camera_filters.dart';
import '../widgets/camera_preview_pane.dart';
import '../services/melody_session.dart';
import '../widgets/melody_lane.dart';
import '../widgets/pitch_graph_panel.dart';
import '../widgets/score_result_view.dart';
import 'song_result_screen.dart';

part 'karaoke_screen.dart';

const _pink = Color(0xFFFF8FCB);

/// Karaoke en tiempo real pensado para grabarse: la melodia avanza como un
/// rayo celeste mientras el piano la marca suave, tu voz se dibuja encima
/// en el mismo instante y cada nota se juzga con TODO lo que cantaste
/// durante ella (no con un instante). "Grabar y cantar" guarda el video
/// en la galeria (Movies/VOICEA).
class SongPerformanceScreen extends StatefulWidget {
  const SongPerformanceScreen({super.key, required this.song, required this.authService, required this.repositories});

  final Song song;
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<SongPerformanceScreen> createState() => _SongPerformanceScreenState();
}

enum _Step { idle, countdown, singing, done }

/// Las notas de la cancion se estiran un poco para que se puedan cantar
/// comodas, y hay una entrada antes de la primera.
const _tempo = 1.5;
const _leadIn = 1.6;

/// Al principio de cada nota suena el piano: esas lecturas no se juzgan.
const _judgeFrom = 0.3;

class _SongPerformanceScreenState extends State<SongPerformanceScreen>
    with _FiltersSheetMixin, SingleTickerProviderStateMixin {
  /// La pista "cielo de estrellas" de los ejercicios: la estrellita guia la
  /// melodia y tu voz deja su estela; se repinta con la pantalla (60 fps).
  final _lane = MelodyLaneState();
  late final _laneTicker = createTicker((_) {
    if (_clock.isRunning) _lane.tick(_clock.elapsedMicroseconds / 1000);
  });

  void _buildLane() {
    _lane.setSession(
      MelodySession.timed([
        for (var i = 0; i < _midiNotes.length; i++)
          (_midiNotes[i], (_starts[i] + _leadIn) * 1000, (_starts[i] + _durations[i] + _leadIn) * 1000),
      ]),
    );
  }

  late final _timeline = SongTimeline.fromJson(widget.song.lyricsAndMelody!);
  late final _baseNotes = _timeline.notes.map((n) => n.midiNote).toList();

  /// Tono de la cancion en semitonos: se ajusta solo a tu tesitura (si
  /// hiciste la prueba de rango) y se puede cambiar con - / +. Cantar en
  /// un tono comodo es lo que mas mejora la precision.
  int _transpose = 0;

  /// Filtro de camara elegido (queda guardado para la proxima).
  @override
  CameraFilter _filter = CameraFilter.natural;

  /// Efecto de voz para el video (EQ / reverb); queda guardado.
  @override
  VoiceEffect _voiceEffect = VoiceEffect.estudio;
  @override
  SkinSmoothing _smoothing = SkinSmoothing.off;
  bool _autoKey = false;
  late List<int> _midiNotes = List.of(_baseNotes);
  late final _lyrics = _timeline.notes.map((n) => n.text).toList();
  // Tolerancia de karaoke: +-35 cents es "bien" (una voz real nunca es
  // perfectamente recta).
  final _engine = PitchExerciseEngine(inTuneCentsThreshold: 35, closeCentsThreshold: 90);
  final _piano = PianoPlayer();
  late final _mic = RecordMicrophoneManager();
  final _recorder = ScreenRecorder();
  @override
  final _cameraKey = GlobalKey<CameraPreviewPaneState>();

  final _adService = AdService();
  final _level = ValueNotifier<double>(0);
  final _liveMidi = ValueNotifier<double?>(null);
  final _countdown = ValueNotifier<int?>(null);

  final _results = <NoteAttemptResult>[];
  late final _judgements = List<NoteJudgement?>.filled(_midiNotes.length, null);

  /// Puntos tipo SingStar: calificacion, puntos y bonus de frase por nota
  /// (reglas en KaraokeScoring).
  late final _scoring = KaraokeScoring(starts: _starts, durations: _durations, lyrics: _lyrics);
  late final _grades = List<NoteGrade?>.filled(_midiNotes.length, null);
  late final _notePoints = List<int>.filled(_midiNotes.length, 0);
  late final _phraseBonus = List<int>.filled(_midiNotes.length, 0);

  /// Mejor puntaje anterior en esta cancion (en este celular).
  int? _previousBest;
  String get _bestKey => 'song_best_points_v1_${widget.song.id}';
  int _currentIndex = 0;
  _Step _step = _Step.idle;
  DateTime? _startedAt;
  bool _isPro = false;
  bool _recording = false;

  StreamSubscription<Float32List>? _micSub;
  StreamSubscription<Uint8List>? _rawSub;

  /// Mezcla y master del audio del video (voz + piano), mientras se graba.
  VideoMixer? _mixer;

  /// Version nativa vieja sin "pianoPcm": el piano lo mezcla Android.
  bool _nativePiano = false;

  /// Demora parlante -> oido -> microfono de ESTE celular. Se mide con las
  /// notas de la cuenta regresiva y se guarda para la proxima.
  int _latencyUs = 250000;
  LatencyMeter? _meter;
  static const _latencyKey = 'audio_latency_us_v1';

  /// El piano se manda a sonar antes para que lo escuches justo cuando la
  /// nota llega a la linea (el parlante tarda en sonar).
  double get _pianoLead => ((_latencyUs - 40000) / 1e6).clamp(0.0, 0.4);

  /// Tiempos de cada cuadro de la app mientras se graba (para medir fluidez).
  final List<ui.FrameTiming> _timings = [];
  void _onTimings(List<ui.FrameTiming> timings) => _timings.addAll(timings);

  /// Resumen de la grabacion: lo que midio Android + lo que tardo la app.
  String _recordStats() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    final native = _recorder.lastStats ?? '';
    if (_timings.length < 10) return native;
    final span =
        (_timings.last.timestampInMicroseconds(ui.FramePhase.rasterFinish) -
            _timings.first.timestampInMicroseconds(ui.FramePhase.vsyncStart)) /
        1e6;
    double avg(Duration Function(ui.FrameTiming) f) =>
        _timings.map((t) => f(t).inMicroseconds).reduce((a, b) => a + b) / _timings.length / 1000;
    final app =
        'app ${(_timings.length / span).toStringAsFixed(0)} fps '
        '(UI ${avg((t) => t.buildDuration).toStringAsFixed(1)} ms · '
        'GPU ${avg((t) => t.rasterDuration).toStringAsFixed(1)} ms)';
    debugPrint('STARSVOICE grabacion: $native · $app');
    return '$native · $app';
  }

  bool _micOn = false;
  // Afinacion en vivo: lecturas cada ~23 ms, rango acotado a la cancion
  // y suavizado (ver LivePitchTracker).
  late final _tracker = LivePitchTracker.forNotes(_midiNotes, sampleRate: _mic.sampleRate);

  // Linea de tiempo de la cancion (segundos).
  // Las canciones reales (con su momento exacto por nota) van a su ritmo
  // original; los ejercicios melodicos se estiran para cantarlos comodo.
  late final double _speed = _timeline.isTimed ? 1.0 : _tempo;
  late final List<double> _starts = () {
    var t = 0.0;
    return [
      for (final n in _timeline.notes)
        n.startMs != null
            ? n.startMs! * _speed / 1000
            : (t += n.durationMs * _speed / 1000) - n.durationMs * _speed / 1000,
    ];
  }();
  late final List<double> _durations = [for (final n in _timeline.notes) n.durationMs * _speed / 1000];

  /// Desde cuando se juzga cada nota: se saltea el toque del piano, pero en
  /// notas cortas (canciones rapidas) solo un poquito.
  double _judgeFromFor(int i) => math.min(_judgeFrom, _durations[i] * 0.35);
  late final _windows = [
    for (var i = 0; i < _midiNotes.length; i++)
      SungNoteWindow(
        targetMidi: _midiNotes[i],
        expectedReadings: (_durations[i] - _judgeFromFor(i)) * _tracker.readingsPerSecond,
      ),
  ];
  final _clock = Stopwatch();
  Timer? _loop;
  Completer<void>? _finished;
  int _nextToPlay = 0;
  int _nextToJudge = 0;
  int? _sounding;

  double _songTime() => _clock.elapsedMicroseconds / 1e6 - _leadIn;

  int? _noteAt(double time) {
    for (var i = 0; i < _starts.length; i++) {
      if (time >= _starts[i] && time < _starts[i] + _durations[i]) return i;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    PianoPlayer.preload([..._midiNotes, 79, 84]);
    _buildLane();
    _autoTranspose();
    SharedPreferences.getInstance()
        .then((prefs) {
          final saved = prefs.getInt(_latencyKey);
          if (saved != null) _latencyUs = saved;
          _previousBest = prefs.getInt(_bestKey);
        })
        .catchError((_) {});
    CameraFilter.load().then((f) {
      if (mounted) setState(() => _filter = f);
    });
    VoiceEffect.load().then((e) {
      if (mounted) setState(() => _voiceEffect = e);
    });
    SkinSmoothing.loadShader().then((_) => SkinSmoothing.load()).then((s) {
      if (mounted) setState(() => _smoothing = s);
    });
  }

  @override
  void dispose() {
    _loop?.cancel();
    _laneTicker.dispose();
    _lane.dispose();
    if (_recording) unawaited(_recorder.stop());
    _rawSub?.cancel();
    _micSub?.cancel();
    _mic.dispose();
    _piano.dispose();
    _level.dispose();
    _liveMidi.dispose();
    _countdown.dispose();
    super.dispose();
  }

  Future<void> _autoTranspose() async {
    final profile = await VoiceProfileStore.load();
    if (profile == null || !mounted || _step != _Step.idle) return;
    // El centro comodo de tu voz: tu tesitura si hiciste la prueba de rango;
    // si no, el tipico de tu tipo de voz (de "Conoce tu voz").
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
    final songCenter = (_baseNotes.reduce(math.min) + _baseNotes.reduce(math.max)) / 2;
    // La cancion entera se lleva a tu zona comoda (hasta una octava), asi el
    // piano, el rayo y las notas quedan donde vos cantas.
    final shift = (center - songCenter).round().clamp(-12, 12);
    _autoKey = true;
    _setTranspose(shift);
  }

  void _setTranspose(int value) {
    setState(() {
      _transpose = value.clamp(-12, 12);
      _midiNotes = [for (final n in _baseNotes) n + _transpose];
    });
    _buildLane();
    PianoPlayer.preload(_midiNotes);
  }

  // --- Microfono continuo: afinacion en vivo + audio del video. ---

  Future<bool> _ensureMic() async {
    if (_micOn) return true;
    if (!await ensureMicrophoneAccess(context)) return false;
    await _mic.start();
    _micOn = true;
    _micSub = _mic.audioStream.listen(_onAudio);
    return true;
  }

  void _onAudio(Float32List chunk) {
    _meter?.addAudio(chunk);
    _level.value = _rmsLevel(chunk);
    final readings = _tracker.add(chunk);
    final current = _tracker.current;
    _mixer?.voiceActive = current != null;
    if (current == null) {
      _liveMidi.value = null;
      return;
    }
    // Si canta en otra octava, la linea se dibuja en la octava de la nota.
    final target = _midiNotes[(_sounding ?? _currentIndex).clamp(0, _midiNotes.length - 1)];
    _liveMidi.value = NoteJudge.foldToTarget(current, target);
    if (_step != _Step.singing) return;
    _lane.addVoice(_clock.elapsedMicroseconds / 1000, _liveMidi.value!);
    // El microfono llega ~80 ms tarde.
    final now = _songTime() - 0.08;
    final i = _noteAt(now);
    if (i == null) return;
    final into = now - _starts[i];
    if (into < _judgeFromFor(i)) return;
    for (final reading in readings) {
      _windows[i].add(reading.midi, into);
    }
  }

  Future<void> _stopMic() async {
    await _micSub?.cancel();
    _micSub = null;
    await _mic.stop();
    _micOn = false;
    _level.value = 0;
    _liveMidi.value = null;
  }

  // --- Flujo ---

  Future<void> _recordAndSing() async {
    if (!await _ensureMic()) return;
    final pianoNotes = {for (final m in _midiNotes) PianoPlayer.sampleMidi(m)}.toList();
    // Estereo si la version instalada lo soporta (sala con amplitud).
    final channels = await _recorder.stereoSupported() ? 2 : 1;
    final status = await _recorder.start(sampleRate: _mic.sampleRate, channels: channels);
    if (!mounted) return;
    switch (status) {
      case ScreenRecordStart.needsUpdate:
        _snack(
          t('Para grabar video instala la version nueva de StarsVoice (1.0.5). Mientras tanto podes cantar sin grabar.'),
        );
        return;
      case ScreenRecordStart.denied:
        _snack(t('No se pudo empezar a grabar la pantalla.'));
        return;
      case ScreenRecordStart.started:
        break;
    }
    // El audio del video se mezcla y masteriza aca: tu voz con su efecto +
    // el piano (las notas se cargan durante la cuenta regresiva).
    final mixer = VideoMixer(_voiceEffect, sampleRate: _mic.sampleRate, channels: channels)..latencyUs = _latencyUs;
    _mixer = mixer;
    _nativePiano = false;
    unawaited(
      _recorder.pianoSamples(pianoNotes, _mic.sampleRate).then((samples) {
        if (samples.isEmpty) {
          _nativePiano = true;
        } else {
          mixer.addPianoSamples(samples);
        }
      }),
    );
    _rawSub = _mic.rawPcmStream.listen((pcm) => _recorder.addAudio(mixer.process(pcm)));
    _timings.clear();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    setState(() => _recording = true);
    await _sing();
  }

  Future<void> _sing() async {
    if (!await _ensureMic()) return;
    setState(() => _step = _Step.countdown);
    // Cuenta con piano: 3 notas que ademas sirven para medir cuanto tarda
    // este celular en hacerlas sonar (y asi sincronizar piano, voz y video).
    final meter = LatencyMeter(_mic.sampleRate);
    _meter = meter;
    for (var n = 3; n >= 1; n--) {
      _countdown.value = n;
      unawaited(_piano.play(n == 1 ? 84 : 79, volume: 0.45));
      meter.addNote();
      await Future.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;
    }
    _meter = null;
    final measured = meter.estimateUs();
    if (measured != null) {
      _latencyUs = measured;
      unawaited(SharedPreferences.getInstance().then((p) => p.setInt(_latencyKey, measured)).catchError((_) => false));
    }
    _mixer?.latencyUs = _latencyUs;
    _countdown.value = null;
    await _start();
  }

  Future<void> _start() async {
    _startedAt = DateTime.now();
    unawaited(_adService.loadInterstitial());
    try {
      final entitlement = await widget.repositories.profile.fetchEntitlement(widget.authService.currentUser!.id);
      _isPro = entitlement.isPro;
    } catch (_) {
      _isPro = false;
    }

    _finished = Completer<void>();
    setState(() => _step = _Step.singing);
    _clock
      ..reset()
      ..start();
    _loop = Timer.periodic(const Duration(milliseconds: 16), (_) => _tick());
    _laneTicker.start();
    await _finished!.future;
    _laneTicker.stop();
    if (!mounted) return;
    setState(() => _step = _Step.done);

    if (_recording) {
      // Unos segundos mas para que el video termine con el puntaje.
      await Future.delayed(const Duration(milliseconds: 2200));
      await _rawSub?.cancel();
      _rawSub = null;
      _mixer = null;
      final saved = await _recorder.stop();
      _recording = false;
      _snack(
        saved == null
            ? t('No se pudo guardar el video.')
            : t('Video guardado en tu galeria (Movies/StarsVoice) · {stats}', {'stats': _recordStats()}),
      );
    }
    await _stopMic();
    if (!mounted) return;
    await _saveAndShowResult();
  }

  /// Avanza la cancion: toca el piano al empezar cada nota (corto y suave,
  /// para que no tape tu voz) y juzga cada nota cuando termina.
  void _tick() {
    if (!mounted) return;
    final t = _songTime();
    while (_nextToPlay < _midiNotes.length && t >= _starts[_nextToPlay] - _pianoLead) {
      unawaited(_piano.play(_midiNotes[_nextToPlay], volume: 0.5));
      // El video lleva el piano limpio, no solo lo que el microfono oye del parlante.
      if (_recording) {
        final midi = PianoPlayer.sampleMidi(_midiNotes[_nextToPlay]);
        if (_nativePiano) {
          _recorder.addPianoNote(midi, 0.5);
        } else {
          _mixer?.playNote(midi);
        }
      }
      _nextToPlay++;
    }
    final sounding = _noteAt(t);
    if (sounding != _sounding) {
      setState(() {
        _sounding = sounding;
        if (sounding != null) _currentIndex = sounding;
      });
    }
    while (_nextToJudge < _midiNotes.length && t >= _starts[_nextToJudge] + _durations[_nextToJudge] + 0.1) {
      _judge(_nextToJudge);
      _nextToJudge++;
    }
    final end = _starts.last + _durations.last;
    if (_nextToJudge >= _midiNotes.length && t > end + 0.8) {
      _loop?.cancel();
      _clock.stop();
      if (!(_finished?.isCompleted ?? true)) _finished!.complete();
    }
  }

  void _judge(int i) {
    final window = _windows[i];
    final sung = window.sungMidi;
    final timing = window.firstReadingAt == null ? null : (window.firstReadingAt! - _judgeFromFor(i)) * 1000;
    final note = _scoring.add(
      i,
      centsOff: sung == null ? null : (sung - _midiNotes[i]) * 100,
      hitTight: window.hitRatio(toleranceCents: 20),
      hitLoose: window.hitRatio(toleranceCents: 50),
      coverage: window.coverage,
      timingMs: timing,
      // Notas tan cortas que el detector casi no llega a leerlas: si no se
      // oyeron, no cuentan (no se castiga lo que no se puede medir).
      scorable: window.expectedReadings >= 6,
    );
    if (note == null) return;
    // Vibracion corta cuando sube el multiplicador o cerras una frase perfecta.
    if (note.multiplierUp) {
      unawaited(HapticFeedback.mediumImpact());
    } else if (note.phraseBonus > 0) {
      unawaited(HapticFeedback.lightImpact());
    }
    final grade = note.grade;
    setState(() {
      _phraseBonus[i] = note.phraseBonus;
      if (grade == null) return;
      var result = _engine.judgeNote(
        targetMidi: _midiNotes[i],
        detectedHz: sung == null ? null : midiToHz(sung),
        timingOffsetMs: timing,
      );
      // PERFECTO o GENIAL cuenta como afinada aunque el vibrato o un ataque
      // largo corran un poco la mediana.
      if (sung != null && grade.isHit && result.judgement != NoteJudgement.correct) {
        result = NoteAttemptResult(
          targetMidi: _midiNotes[i],
          judgement: NoteJudgement.correct,
          centsOff: (sung - _midiNotes[i]) * 100,
          timingOffsetMs: timing,
        );
      }
      _results.add(result);
      _judgements[i] = result.judgement;
      _lane.markJudged({i: _laneColor[result.judgement]!});
      _grades[i] = grade;
      _notePoints[i] = note.points;
    });
  }

  Future<void> _stopRecordingEarly() async {
    if (!_recording) return;
    await _rawSub?.cancel();
    _rawSub = null;
    _mixer = null;
    setState(() => _recording = false);
    final saved = await _recorder.stop();
    _snack(
      saved == null
          ? t('No se pudo guardar el video.')
          : t('Video guardado en tu galeria (Movies/StarsVoice) · {stats}', {'stats': _recordStats()}),
    );
  }

  void _snack(String text) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _saveAndShowResult() async {
    final score = _engine.score(_results);
    final stats = _scoring.stats(previousBest: _previousBest);
    if (stats.isNewBest) {
      unawaited(
        SharedPreferences.getInstance().then((p) => p.setInt(_bestKey, stats.points)).catchError((_) => false),
      );
    }
    final userId = widget.authService.currentUser!.id;
    final durationSeconds = DateTime.now().difference(_startedAt!).inSeconds;
    // Las canciones del celular (libres o importadas) no existen en el
    // servidor: el resultado se muestra igual pero no se sube.
    if (!LocalSongStore.isLocal(widget.song)) {
      try {
        await widget.repositories.song.saveAttempt(
          userId: userId,
          songId: widget.song.id,
          pitchAccuracy: score.pitchAccuracy,
          rhythmAccuracy: score.rhythmAccuracy,
          stability: score.stability,
          melodicPrecision: score.melodicPrecision,
          overallScoreOutOfTen: score.overallScore / 10,
          durationSeconds: durationSeconds,
        );
      } catch (_) {}
    }

    if (!_isPro) await _adService.showInterstitialIfReady();

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => SongResultScreen(score: score, xpEarned: xpForScore(score.overallScore), stats: stats),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final done = _step == _Step.done;
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: Stack(
        children: [
          // Fondo por si no hay camara (sin permiso / sin camara).
          const AmbientOrb(color: AppColors.violet, top: -160, left: -80, size: 380, opacity: 0.28),
          const AmbientOrb(color: _pink, top: 360, right: -140, size: 320, opacity: 0.14, delay: Duration(seconds: 3)),
          // Camara a pantalla completa con filtro dreamy.
          Positioned.fill(
            child: CameraPreviewPane(key: _cameraKey, cinematic: true, filter: _filter, smoothing: _smoothing),
          ),
          const Positioned.fill(child: IgnorePointer(child: _Vignette())),
          Positioned.fill(child: VoiceAura(level: _level)),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _GlassIconButton(icon: Icons.arrow_back, onTap: () => Navigator.of(context).maybePop()),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Column(
                            children: [
                              RichText(
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                text: _titleSpan(context, widget.song.title),
                              ),
                              Text(
                                t('Frase {i} de {n}', {
                                  'i': _scoring.phraseOf(_currentIndex) + 1,
                                  'n': _scoring.phraseCount,
                                }),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.mono(size: 10, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ),
                      _FilterButton(onTap: _openFilters),
                      const SizedBox(width: 8),
                      _GlassIconButton(icon: Icons.cameraswitch, onTap: () => _cameraKey.currentState?.flipCamera()),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    children: [
                      if (_recording) _RecChip(onStop: _stopRecordingEarly) else const _LiveChip(),
                      // Al terminar, los puntos pasan al cartel final.
                      if (!done) ...[const SizedBox(width: AppSpacing.sm), _PointsChip(points: _scoring.points)],
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          _statusText(),
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.white,
                            shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                // Al terminar, el cartel y el panel se van (fundido hacia
                // abajo) y queda solo el puntaje final: un overlay a la vez.
                IgnorePointer(
                  ignoring: done,
                  child: AnimatedOpacity(
                    opacity: done ? 0 : 1,
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOut,
                    child: AnimatedSlide(
                      offset: done ? const Offset(0, 0.12) : Offset.zero,
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeInCubic,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TuningHint(
                            liveMidi: _liveMidi,
                            targetMidi: _sounding == null ? null : _midiNotes[_sounding!].toDouble(),
                            singing: _step == _Step.singing,
                            waitLabel: _step == _Step.singing && _songTime() > _starts.first ? t('RESPIRA') : null,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          _StarLanePanel(
                            lane: _lane,
                            level: _level,
                            lyrics: KaraokeLyrics(
                              lyrics: _lyrics,
                              currentIndex: _currentIndex,
                              judgements: _judgements,
                              singing: _step == _Step.singing,
                              durations: _durations,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (_step == _Step.idle) ...[
                  _KeyControl(
                    transpose: _transpose,
                    auto: _autoKey,
                    onChanged: (v) {
                      _autoKey = false;
                      _setTranspose(v);
                      unawaited(_piano.play(_midiNotes.first, volume: 0.7));
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: GradientButton(label: t('GRABAR Y CANTAR'), icon: Icons.circle, onPressed: _recordAndSing),
                  ),
                  TextButton(
                    onPressed: _sing,
                    child: Text(
                      t('Cantar sin grabar'),
                      style: AppTypography.mono(size: 11, color: Colors.white, letterSpacing: 1.4),
                    ),
                  ),
                ] else
                  const SizedBox(height: 24),
                const SizedBox(height: AppSpacing.md),
              ],
            ),
          ),
          // Sello de VOICEA: sale en el video grabado, para que se sepa de
          // donde viene.
          if (!done)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 110,
              left: 18,
              child: const IgnorePointer(child: _MaybeWatermark()),
            ),
          if (done) Positioned.fill(child: _FinalScore(stats: _scoring.stats(previousBest: _previousBest))),
          Positioned.fill(
            child: IgnorePointer(child: _CountdownOverlay(countdown: _countdown)),
          ),
        ],
      ),
    );
  }

  String _statusText() {
    switch (_step) {
      case _Step.idle:
        return t('Grabate y segui las notas');
      case _Step.countdown:
        return t('Preparate...');
      case _Step.singing:
        return t('Canta sobre el rayo');
      case _Step.done:
        // Lo dice el cartel final (aca quedaba cortado).
        return '';
    }
  }
}

const _laneColor = {
  NoteJudgement.correct: AppColors.success,
  NoteJudgement.sharp: AppColors.sharp,
  NoteJudgement.flat: AppColors.flat,
  NoteJudgement.missed: AppColors.error,
};

/// Panel de la pista de estrellas + la letra, sobre la camara. El borde
/// brilla con el volumen de tu voz.
class _StarLanePanel extends StatelessWidget {
  const _StarLanePanel({required this.lane, required this.level, required this.lyrics});
  final MelodyLaneState lane;
  final ValueListenable<double> level;
  final Widget lyrics;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: ValueListenableBuilder<double>(
        valueListenable: level,
        builder: (context, v, child) => Container(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xD90A0D24), Color(0xF2060818)],
            ),
            border: Border.all(color: Color.lerp(const Color(0x33FFC46B), const Color(0xCCFFC46B), v)!, width: 1.2),
            boxShadow: [BoxShadow(color: const Color(0xFFFFC46B).withValues(alpha: 0.25 * v), blurRadius: 24)],
          ),
          child: child,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 210,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: MelodyLane(state: lane, color: const Color(0xFFFFC46B)),
              ),
            ),
            const SizedBox(height: 6),
            lyrics,
          ],
        ),
      ),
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

/// Vineta suave y oscurecido abajo para que las notas se lean sobre la camara.
class _Vignette extends StatelessWidget {
  const _Vignette();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          radius: 1.05,
          colors: [Colors.transparent, Colors.transparent, Color(0x8C000000)],
          stops: [0, 0.55, 1],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x73000000), Colors.transparent, Colors.transparent, Color(0xCC05060C)],
            stops: [0, 0.18, 0.45, 1],
          ),
        ),
      ),
    );
  }
}

/// Selector de tono: - TONO +2 + (AUTO si lo eligio la app por tu voz).
class _KeyControl extends StatelessWidget {
  const _KeyControl({required this.transpose, required this.auto, required this.onChanged});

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
        height: 36,
        child: Center(
          child: Text(label, style: AppTypography.mono(size: 18, color: Colors.white, letterSpacing: 0)),
        ),
      ),
    );
    final value = transpose == 0 ? t('ORIGINAL') : t('TONO {n}', {'n': '${transpose > 0 ? '+' : ''}$transpose'});
    return Material(
      color: Colors.black.withValues(alpha: 0.4),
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

class _CountdownOverlay extends StatelessWidget {
  const _CountdownOverlay({required this.countdown});
  final ValueNotifier<int?> countdown;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int?>(
      valueListenable: countdown,
      builder: (context, value, _) {
        if (value == null) return const SizedBox.shrink();
        return Center(
          child: TweenAnimationBuilder<double>(
            key: ValueKey(value),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 780),
            builder: (context, t, _) {
              final scale = 1.8 - 0.8 * Curves.easeOutBack.transform(t.clamp(0.0, 1.0));
              final opacity = t < 0.75 ? 1.0 : (1 - (t - 0.75) / 0.25);
              return Opacity(
                opacity: opacity.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: scale,
                  child: Text(
                    '$value',
                    style: AppTypography.statNumber(size: 120, color: Colors.white).copyWith(
                      shadows: const [
                        Shadow(color: _pink, blurRadius: 40),
                        Shadow(color: AppColors.violet, blurRadius: 12),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

/// Cierre del video: el puntaje entra grande antes de ir al resultado.
/// Marca de VOICEA: onda de voz con el degradado aurora + el nombre.
/// Chica arriba durante la cancion; grande en el cierre del video.
class _BrandWatermark extends StatelessWidget {
  const _BrandWatermark({this.large = false});
  final bool large;

  @override
  Widget build(BuildContext context) {
    final iconSize = large ? 30.0 : 16.0;
    return Opacity(
      opacity: large ? 1 : 0.85,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: iconSize + 10,
            height: iconSize + 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(colors: [AppColors.violet, AppColors.blue, AppColors.aqua]),
              boxShadow: [BoxShadow(color: AppColors.violet.withValues(alpha: 0.6), blurRadius: large ? 24 : 10)],
            ),
            alignment: Alignment.center,
            child: Icon(Icons.graphic_eq, size: iconSize, color: const Color(0xFF06101A)),
          ),
          SizedBox(width: large ? 10 : 7),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'StarsVoice',
                style: AppTypography.wordmark.copyWith(
                  fontSize: large ? 30 : 15,
                  height: 1,
                  letterSpacing: large ? 4 : 2.4,
                  shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
                ),
              ),
              if (large)
                Text(
                  t('CANTADO CON STARSVOICE'),
                  style: AppTypography.mono(size: 9, color: AppColors.aqua, letterSpacing: 2.4),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// El sello de VOICEA en el video, salvo que seas Pro y lo hayas sacado.
class _MaybeWatermark extends StatelessWidget {
  const _MaybeWatermark({this.large = false});
  final bool large;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([ProStatus.active, ProStatus.hideWatermark]),
    builder: (context, _) => ProStatus.watermarkHidden ? const SizedBox.shrink() : _BrandWatermark(large: large),
  );
}

/// Cierre del video: un solo cartel ordenado (marca, rango con estrellas,
/// puntaje contando, record y resumen) sobre la camara oscurecida. El
/// panel de notas ya se fue, asi que no se pisa con nada.
class _FinalScore extends StatelessWidget {
  const _FinalScore({required this.stats});
  final SongPerformanceStats stats;

  @override
  Widget build(BuildContext context) {
    final color = rankColor(stats.rank);
    final pill = AppTypography.mono(size: 10, color: Colors.white, letterSpacing: 1.2);
    Widget chip(String text, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        color: Colors.black.withValues(alpha: 0.45),
        border: Border.all(color: c.withValues(alpha: 0.55)),
      ),
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: pill),
    );
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            radius: 0.95,
            colors: [Colors.black.withValues(alpha: 0.62), Colors.black.withValues(alpha: 0.35)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            // Debajo de la barra de arriba (titulo y REC).
            padding: const EdgeInsets.fromLTRB(24, 96, 24, 24),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: 320,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 650),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, child) => Opacity(
                      opacity: v,
                      child: Transform.scale(scale: 0.88 + 0.12 * v, child: child),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const _MaybeWatermark(large: true),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 112,
                          child: Stack(
                            alignment: Alignment.center,
                            clipBehavior: Clip.none,
                            children: [
                              StarBurst(color: color, size: 280, delay: const Duration(milliseconds: 700)),
                              RankBadge(rank: stats.rank, size: 96, delay: const Duration(milliseconds: 500)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        StarRating(stars: stats.stars, size: 22, delay: const Duration(milliseconds: 900)),
                        const SizedBox(height: 12),
                        Text(t('PUNTAJE'), style: AppTypography.mono(size: 12, color: AppColors.aqua, letterSpacing: 4)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: CountUpNumber(
                            value: stats.points,
                            delay: const Duration(milliseconds: 200),
                            duration: const Duration(milliseconds: 1500),
                            style: AppTypography.statNumber(size: 84, color: Colors.white).copyWith(
                              shadows: [
                                Shadow(color: color.withValues(alpha: 0.9), blurRadius: 32),
                                const Shadow(color: _pink, blurRadius: 10),
                              ],
                            ),
                          ),
                        ),
                        if (stats.isNewBest) ...[
                          const SizedBox(height: 4),
                          Text(
                            t('¡NUEVO RÉCORD PERSONAL!'),
                            textAlign: TextAlign.center,
                            style: AppTypography.mono(size: 11, color: AppColors.warning, letterSpacing: 1.8),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            chip('${t('Mejor racha')} x${stats.bestCombo}', AppColors.pink),
                            chip('${t('Perfectas')} ${stats.count(NoteGrade.perfect)}', NoteGrade.perfect.color),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(strokeWidth: 1.6, color: AppColors.aqua),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                t('Calculando resultado...'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.mono(size: 10, color: AppColors.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Boton de filtros: tres circulos de color superpuestos (dibujados, para
/// no depender de un icono).
class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.25),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: const SizedBox(width: 44, height: 44, child: CustomPaint(painter: _FilterGlyph())),
      ),
    );
  }
}

class _FilterGlyph extends CustomPainter {
  const _FilterGlyph();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const r = 6.5;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final (dx, dy, color) in [
      (0.0, -3.6, AppColors.violet),
      (-3.4, 2.4, AppColors.blue),
      (3.4, 2.4, AppColors.aqua),
    ]) {
      paint.color = color;
      canvas.drawCircle(c + Offset(dx, dy), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FilterGlyph oldDelegate) => false;
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.25),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(width: 44, height: 44, child: Icon(icon, color: AppColors.textPrimary, size: 20)),
      ),
    );
  }
}

TextSpan _titleSpan(BuildContext context, String title) {
  final words = title.trim().split(' ');
  final base = Theme.of(
    context,
  ).textTheme.titleMedium?.copyWith(shadows: const [Shadow(color: Colors.black54, blurRadius: 10)]);
  if (words.length < 2) return TextSpan(text: title, style: base);
  final last = words.removeLast();
  return TextSpan(
    style: base,
    children: [
      TextSpan(text: '${words.join(' ')} '),
      TextSpan(
        text: last,
        style: AppTypography.serifItalic(size: base?.fontSize ?? 16, color: AppColors.aqua),
      ),
    ],
  );
}

class _PointsChip extends StatelessWidget {
  const _PointsChip({required this.points});
  final int points;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${t('PUNTOS')} ', style: AppTypography.mono(size: 9, color: AppColors.textTertiary)),
          // Los puntos suben contando cada vez que se juzga una nota.
          CountUpNumber(
            value: points,
            duration: const Duration(milliseconds: 600),
            style: AppTypography.mono(size: 11, color: AppColors.aqua),
          ),
        ],
      ),
    );
  }
}

class _LiveChip extends StatelessWidget {
  const _LiveChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(color: AppColors.aqua, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(t('EN VIVO'), style: AppTypography.mono(size: 10, color: AppColors.textPrimary)),
        ],
      ),
    );
  }
}

/// "REC 00:12" con punto rojo titilando; tocarlo corta la grabacion.
class _RecChip extends StatefulWidget {
  const _RecChip({required this.onStop});
  final VoidCallback onStop;

  @override
  State<_RecChip> createState() => _RecChipState();
}

class _RecChipState extends State<_RecChip> {
  final _clock = Stopwatch()..start();
  late final Timer _timer = Timer.periodic(const Duration(milliseconds: 500), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = _clock.elapsed.inSeconds;
    final blink = _clock.elapsedMilliseconds ~/ 500 % 2 == 0;
    final label = '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    return GestureDetector(
      onTap: widget.onStop,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedOpacity(
              opacity: blink ? 1 : 0.25,
              duration: const Duration(milliseconds: 200),
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(color: AppColors.error, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(width: 6),
            Text('REC $label', style: AppTypography.mono(size: 10, color: Colors.white)),
          ],
        ),
      ),
    );
  }
}

/// Panel de filtros (camara, suavizado de piel, efecto de voz): lo comparten
/// la cancion con notas y el karaoke con pista.
mixin _FiltersSheetMixin<T extends StatefulWidget> on State<T> {
  CameraFilter get _filter;
  set _filter(CameraFilter value);
  SkinSmoothing get _smoothing;
  set _smoothing(SkinSmoothing value);
  VoiceEffect get _voiceEffect;
  set _voiceEffect(VoiceEffect value);
  GlobalKey<CameraPreviewPaneState> get _cameraKey;

  Future<void> _openFilters() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black26,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Container(
          // Arriba de los botones del celular (barra de gestos o de 3 botones).
          margin: EdgeInsets.fromLTRB(12, 0, 12, 12 + MediaQuery.viewPaddingOf(context).bottom),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
          decoration: BoxDecoration(
            color: const Color(0xF20B0F22),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('FILTRO DE CÁMARA'),
                  style: AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 2.4),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 128,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: CameraFilter.values.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final filter = CameraFilter.values[i];
                      final selected = filter == _filter;
                      return GestureDetector(
                        onTap: () {
                          setState(() => _filter = filter);
                          setSheet(() {});
                          filter.save();
                        },
                        child: Column(
                          children: [
                            AnimatedContainer(
                              duration: AppMotion.fast,
                              width: 78,
                              height: 100,
                              padding: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                gradient: selected ? AppColors.gradientPrimary : null,
                                color: selected ? null : Colors.white.withValues(alpha: 0.08),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(15.5),
                                child:
                                    _cameraKey.currentState?.filterThumbnail(filter) ??
                                    DecoratedBox(
                                      decoration: BoxDecoration(gradient: LinearGradient(colors: filter.swatch)),
                                    ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              filter.label,
                              style: AppTypography.mono(
                                size: 9.5,
                                color: selected ? Colors.white : AppColors.textSecondary,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  t('SUAVIZAR PIEL'),
                  style: AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 2.4),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final level in SkinSmoothing.values)
                      GestureDetector(
                        onTap: () {
                          setState(() => _smoothing = level);
                          setSheet(() {});
                          level.save();
                        },
                        child: AnimatedContainer(
                          duration: AppMotion.fast,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            gradient: level == _smoothing ? AppColors.gradientWarm : null,
                            color: level == _smoothing ? null : Colors.white.withValues(alpha: 0.06),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                          ),
                          child: Text(
                            level.label,
                            style: AppTypography.mono(
                              size: 10.5,
                              color: level == _smoothing ? const Color(0xFF1A0712) : Colors.white,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  t('EFECTO DE VOZ EN EL VIDEO'),
                  style: AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 2.4),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final effect in VoiceEffect.values)
                      GestureDetector(
                        onTap: () {
                          setState(() => _voiceEffect = effect);
                          setSheet(() {});
                          effect.save();
                        },
                        child: AnimatedContainer(
                          duration: AppMotion.fast,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            gradient: effect == _voiceEffect ? AppColors.gradientPrimary : null,
                            color: effect == _voiceEffect ? null : Colors.white.withValues(alpha: 0.06),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                          ),
                          child: Text(
                            effect.label,
                            style: AppTypography.mono(
                              size: 10.5,
                              color: effect == _voiceEffect ? const Color(0xFF06101A) : Colors.white,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(_voiceEffect.hint, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 16),
                Text(
                  t('MARCA DE AGUA EN EL VIDEO'),
                  style: AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 2.4),
                ),
                const SizedBox(height: 10),
                ListenableBuilder(
                  listenable: Listenable.merge([ProStatus.active, ProStatus.hideWatermark]),
                  builder: (context, _) => Wrap(
                    spacing: 8,
                    children: [
                      for (final hide in [false, true])
                        GestureDetector(
                          onTap: () {
                            if (hide && !ProStatus.isPro) {
                              ScaffoldMessenger.maybeOf(this.context)?.showSnackBar(
                                SnackBar(
                                  content: Text(t('Grabar sin marca de agua es de StarsVoice Pro (Inicio → Tu coach).')),
                                ),
                              );
                              return;
                            }
                            ProStatus.setHideWatermark(hide);
                          },
                          child: AnimatedContainer(
                            duration: AppMotion.fast,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              gradient: ProStatus.watermarkHidden == hide ? AppColors.gradientWarm : null,
                              color: ProStatus.watermarkHidden == hide ? null : Colors.white.withValues(alpha: 0.06),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                            ),
                            child: Text(
                              hide ? (ProStatus.isPro ? t('Sin marca') : t('Sin marca · PRO')) : t('Con marca StarsVoice'),
                              style: AppTypography.mono(
                                size: 10.5,
                                color: ProStatus.watermarkHidden == hide ? const Color(0xFF1A0712) : Colors.white,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
