part of 'song_performance_screen.dart';

/// Karaoke con pista (paquete .karl): suena la instrumental, la letra avanza
/// palabra por palabra y ves tu voz en vivo. El paquete no trae la melodia
/// en notas, asi que no hay puntaje por nota: al final se muestra cuanto de
/// la letra cantaste. Graba igual que las canciones (camara + filtros + voz
/// con efecto + la pista mezclada en el video).
class KaraokeScreen extends StatefulWidget {
  const KaraokeScreen({super.key, required this.song, required this.karaoke});

  final Song song;
  final KaraokeSong karaoke;

  @override
  State<KaraokeScreen> createState() => _KaraokeScreenState();
}

enum _KaraokeStep { idle, countdown, singing, done }

class _KaraokeScreenState extends State<KaraokeScreen> with _FiltersSheetMixin {
  late final _mic = RecordMicrophoneManager();
  late final _tracker = LivePitchTracker(sampleRate: _mic.sampleRate, minHz: 70, maxHz: 1100);
  final _recorder = ScreenRecorder();
  final _piano = PianoPlayer();
  final _player = AudioPlayer()
    ..setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
  @override
  final _cameraKey = GlobalKey<CameraPreviewPaneState>();
  @override
  CameraFilter _filter = CameraFilter.natural;
  @override
  SkinSmoothing _smoothing = SkinSmoothing.off;
  @override
  VoiceEffect _voiceEffect = VoiceEffect.estudio;

  final _level = ValueNotifier<double>(0);
  final _time = ValueNotifier<double>(-3);
  final _countdown = ValueNotifier<int?>(null);
  final _clock = Stopwatch();

  /// Tu voz de los ultimos segundos: (segundo de cancion, nota o null).
  final List<(double, double?)> _trail = [];
  StreamSubscription<Float32List>? _micSub;
  StreamSubscription<Uint8List>? _rawSub;
  Timer? _loop;
  VideoMixer? _mixer;
  LatencyMeter? _meter;
  bool _micOn = false;
  bool _recording = false;
  _KaraokeStep _step = _KaraokeStep.idle;
  int _latencyUs = 250000;
  double _wordSeconds = 0;
  double _voicedSeconds = 0;

  double get _audioLead => ((_latencyUs - 40000) / 1e6).clamp(0.0, 0.4);
  double _songTime() => _clock.elapsedMicroseconds / 1e6 - _audioLead;

  @override
  void initState() {
    super.initState();
    PianoPlayer.preload(const [79, 84]);
    CameraFilter.load().then((f) {
      if (mounted) setState(() => _filter = f);
    });
    VoiceEffect.load().then((e) {
      if (mounted) setState(() => _voiceEffect = e);
    });
    SkinSmoothing.loadShader().then((_) => SkinSmoothing.load()).then((s) {
      if (mounted) setState(() => _smoothing = s);
    });
    SharedPreferences.getInstance()
        .then((prefs) {
          final saved = prefs.getInt('audio_latency_us_v1');
          if (saved != null) _latencyUs = saved;
        })
        .catchError((_) {});
  }

  @override
  void dispose() {
    _loop?.cancel();
    if (_recording) unawaited(_recorder.stop());
    _rawSub?.cancel();
    _micSub?.cancel();
    _mic.dispose();
    _player.dispose();
    _piano.dispose();
    _level.dispose();
    _time.dispose();
    _countdown.dispose();
    super.dispose();
  }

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
    _tracker.add(chunk);
    final current = _tracker.current;
    _mixer?.voiceActive = current != null;
    if (_step != _KaraokeStep.singing) return;
    final t = _songTime();
    // Con melodia: tu voz se dibuja en la octava de la nota (cantar una
    // octava abajo vale) y cada nota acumula cuanto la cantaste afinada.
    final note = _noteAt(t - 0.08);
    final shown = current == null || note == null
        ? current
        : NoteJudge.foldToTarget(current, widget.karaoke.notes[note].midi);
    _trail.add((t, shown));
    _trail.removeWhere((p) => p.$1 < t - 5);
    if (note != null) {
      final (sung, hits) = _noteStats[note] ?? (0, 0);
      final inTune = shown != null && (shown - widget.karaoke.notes[note].midi).abs() <= 0.5;
      _noteStats[note] = (sung + 1, hits + (inTune ? 1 : 0));
    }
    // Cuanto de la letra cantaste: tiempo con voz mientras habia palabras.
    final dt = chunk.length / _mic.sampleRate;
    final inWord = widget.karaoke.lines.any((l) => l.words.any((w) => t >= w.start && t <= w.end + 0.15));
    if (inWord) {
      _wordSeconds += dt;
      if (current != null) _voicedSeconds += dt;
    }
  }

  /// Notas cantadas: lecturas totales y afinadas (+-50 cents) por nota.
  final Map<int, (int, int)> _noteStats = {};

  int? _noteAt(double t) {
    final notes = widget.karaoke.notes;
    for (var i = 0; i < notes.length; i++) {
      if (notes[i].start > t) return null;
      if (t <= notes[i].end) return i;
    }
    return null;
  }

  /// Notas afinadas: la mitad o mas del tiempo dentro de +-50 cents.
  int get _notesHit => _noteStats.values.where((s) => s.$1 >= 3 && s.$2 / s.$1 >= 0.5).length;

  Future<void> _recordAndSing() async {
    if (!await _ensureMic()) return;
    final channels = await _recorder.stereoSupported() ? 2 : 1;
    final status = await _recorder.start(sampleRate: _mic.sampleRate, channels: channels);
    if (!mounted) return;
    if (status != ScreenRecordStart.started) {
      _snack(t('No se pudo empezar a grabar la pantalla.'));
      return;
    }
    final mixer = VideoMixer(_voiceEffect, sampleRate: _mic.sampleRate, channels: channels)..latencyUs = _latencyUs;
    _mixer = mixer;
    // La pista entra al video limpia (no lo poco que el microfono oye del
    // parlante). Si el karaoke es de uso personal (obra de terceros), el
    // formato .karl no permite exportarla: el video va solo con tu voz.
    if (widget.karaoke.shareable) {
      unawaited(
        _recorder.decodeAudio(widget.karaoke.audioPath, _mic.sampleRate).then((pcm) {
          if (pcm != null) mixer.setBacking(pcm);
        }),
      );
    } else {
      _snack(t('Karaoke de uso personal: el video se guarda solo con tu voz, sin la pista.'));
    }
    _rawSub = _mic.rawPcmStream.listen((pcm) => _recorder.addAudio(mixer.process(pcm)));
    setState(() => _recording = true);
    await _sing();
  }

  Future<void> _sing() async {
    if (!await _ensureMic()) return;
    if (!File(widget.karaoke.audioPath).existsSync()) {
      _snack(t('No se encontró la pista de este karaoke. Volvé a importarlo.'));
      return;
    }
    setState(() {
      _step = _KaraokeStep.countdown;
      _trail.clear();
      _noteStats.clear();
      _wordSeconds = 0;
      _voicedSeconds = 0;
    });
    // Cuenta con piano que ademas mide la demora de este celular.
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
      unawaited(
        SharedPreferences.getInstance().then((p) => p.setInt('audio_latency_us_v1', measured)).catchError((_) => false),
      );
    }
    _mixer?.latencyUs = _latencyUs;
    _countdown.value = null;

    await _player.play(DeviceFileSource(widget.karaoke.audioPath));
    _mixer?.startBacking();
    _clock
      ..reset()
      ..start();
    setState(() => _step = _KaraokeStep.singing);
    _loop = Timer.periodic(const Duration(milliseconds: 16), (_) {
      final t = _songTime();
      _time.value = t;
      if (t > widget.karaoke.durationSec + 0.5) unawaited(_finish());
    });
  }

  Future<void> _finish() async {
    if (_step != _KaraokeStep.singing) return;
    _loop?.cancel();
    _clock.stop();
    setState(() => _step = _KaraokeStep.done);
    await _player.stop();
    if (_recording) {
      // Un momento mas para que el video termine con el resumen.
      await Future.delayed(const Duration(milliseconds: 1800));
      await _stopRecording();
    }
    await _micSub?.cancel();
    _micSub = null;
    await _mic.stop();
    _micOn = false;
    _level.value = 0;
  }

  Future<void> _stopRecording() async {
    if (!_recording) return;
    await _rawSub?.cancel();
    _rawSub = null;
    _mixer = null;
    final saved = await _recorder.stop();
    if (mounted) setState(() => _recording = false);
    _snack(
      saved == null
          ? t('No se pudo guardar el video.')
          : t('Video guardado en tu galeria (Movies/StarsVoice) · {stats}', {'stats': _recorder.lastStats ?? ''}),
    );
  }

  void _snack(String text) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final percent = _wordSeconds <= 0 ? 0 : (_voicedSeconds / _wordSeconds * 100).round().clamp(0, 100);
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: Stack(
        children: [
          const AmbientOrb(color: AppColors.pink, top: -160, left: -80, size: 380, opacity: 0.26),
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
                          padding: const EdgeInsets.only(top: 10, left: 8, right: 8),
                          child: Column(
                            children: [
                              Text(
                                widget.song.title,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white),
                              ),
                              Text(
                                t('KARAOKE · PISTA'),
                                style: AppTypography.mono(size: 10, color: AppColors.pink, letterSpacing: 2),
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
                      if (_recording) _RecChip(onStop: _stopRecording) else const _LiveChip(),
                      const Spacer(),
                      if (_step == _KaraokeStep.idle)
                        Text(
                          t('Con auriculares suena mejor'),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.white,
                            shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
                          ),
                        ),
                    ],
                  ),
                ),
                const Spacer(),
                _KaraokePanel(lines: widget.karaoke.lines, notes: widget.karaoke.notes, time: _time, trail: _trail),
                const SizedBox(height: AppSpacing.md),
                if (_step == _KaraokeStep.idle) ...[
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
                ] else if (_step == _KaraokeStep.singing)
                  TextButton(
                    onPressed: _finish,
                    child: Text(
                      t('Terminar'),
                      style: AppTypography.mono(size: 11, color: Colors.white, letterSpacing: 1.4),
                    ),
                  )
                else
                  const SizedBox(height: 24),
                const SizedBox(height: AppSpacing.md),
              ],
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 110,
            left: 18,
            child: const IgnorePointer(child: _MaybeWatermark()),
          ),
          if (_step == _KaraokeStep.done)
            Positioned.fill(
              child: _KaraokeSummary(
                percent: percent,
                notesHit: _notesHit,
                notesTotal: _noteStats.length,
                onAgain: () => setState(() {
                  _step = _KaraokeStep.idle;
                  _time.value = -3;
                }),
              ),
            ),
          Positioned.fill(
            child: IgnorePointer(child: _CountdownOverlay(countdown: _countdown)),
          ),
        ],
      ),
    );
  }
}

/// Letra (frase actual palabra por palabra + la que sigue) y tu voz en vivo.
class _KaraokePanel extends StatelessWidget {
  const _KaraokePanel({required this.lines, required this.notes, required this.time, required this.trail});
  final List<KaraokeLine> lines;
  final List<KaraokeNote> notes;
  final ValueListenable<double> time;
  final List<(double, double?)> trail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [const Color(0xE60B0F22), const Color(0xF2080A16).withValues(alpha: 0.95)],
          ),
          border: Border.all(color: AppColors.pink.withValues(alpha: 0.35)),
        ),
        child: ValueListenableBuilder<double>(
          valueListenable: time,
          builder: (context, tm, _) {
            var index = lines.lastIndexWhere((l) => l.start <= tm + 0.25);
            if (index < 0) index = 0;
            final line = lines[index];
            final next = index + 1 < lines.length ? lines[index + 1] : null;
            final waiting = tm < lines.first.start - 0.25;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 92,
                  child: RepaintBoundary(child: CustomPaint(painter: _VoiceTrailPainter(trail, notes, tm))),
                ),
                const SizedBox(height: 10),
                if (waiting)
                  Text(
                    tm < 0 ? t('Preparate…') : t('Empieza en {n} s', {'n': (lines.first.start - tm).ceil()}),
                    style: AppTypography.mono(size: 11, color: AppColors.textSecondary, letterSpacing: 2),
                  ),
                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, height: 1.3),
                    children: [
                      for (final w in line.words)
                        TextSpan(
                          text: '${w.text} ',
                          style: TextStyle(
                            color: tm >= w.end
                                ? AppColors.aqua
                                : tm >= w.start
                                ? Color.lerp(
                                    Colors.white,
                                    AppColors.aqua,
                                    ((tm - w.start) / (w.end - w.start)).clamp(0.0, 1.0),
                                  )
                                : Colors.white.withValues(alpha: 0.72),
                            shadows: tm >= w.start && tm < w.end
                                ? [Shadow(color: AppColors.aqua.withValues(alpha: 0.8), blurRadius: 14)]
                                : null,
                          ),
                        ),
                    ],
                  ),
                ),
                if (next != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    next.words.map((w) => w.text).join(' '),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textTertiary),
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

/// Tu voz de los ultimos segundos como una linea que avanza, con la nota
/// que cantas. Si el paquete trae la melodia, las notas a cantar aparecen
/// como capsulas que llegan desde la derecha.
class _VoiceTrailPainter extends CustomPainter {
  _VoiceTrailPainter(this.trail, this.notes, this.now);
  final List<(double, double?)> trail;
  final List<KaraokeNote> notes;
  final double now;

  @override
  void paint(Canvas canvas, Size size) {
    const window = 4.0;
    final visible = [
      for (final n in notes)
        if (n.end >= now - window && n.start <= now + 1.2) n,
    ];
    final voiced = [
      for (final p in trail)
        if (p.$2 != null && p.$1 >= now - window) p.$2!,
    ];
    final center = visible.isNotEmpty
        ? visible.map((n) => n.midi).reduce((a, b) => a + b) / visible.length
        : voiced.isEmpty
        ? 60.0
        : (([...voiced]..sort())[voiced.length ~/ 2]);
    double y(double midi) => size.height / 2 - (midi - center) / 14 * size.height;
    double x(double time) => size.width * 0.82 - (now - time) / window * size.width * 0.82;

    // Lineas guia suaves cada 2 semitonos.
    final guide = Paint()..color = Colors.white.withValues(alpha: 0.05);
    for (var m = (center - 6).round(); m <= center + 6; m += 2) {
      canvas.drawLine(Offset(0, y(m.toDouble())), Offset(size.width, y(m.toDouble())), guide);
    }

    // Notas a cantar: la actual brilla, las que vienen llegan desde la derecha.
    for (final n in visible) {
      final active = n.start <= now && now <= n.end;
      final rect = RRect.fromLTRBR(
        x(n.start),
        y(n.midi + 0.42),
        math.max(x(n.end), x(n.start) + 6),
        y(n.midi - 0.42),
        const Radius.circular(8),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = (active ? AppColors.violet : Colors.white).withValues(alpha: active ? 0.55 : 0.16),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = (active ? Colors.white : AppColors.violet).withValues(alpha: 0.6),
      );
      if (active) {
        final label = TextPainter(
          text: TextSpan(
            text: noteWithOctave(n.midi),
            style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        label.paint(canvas, Offset(rect.left + 6, rect.center.dy - label.height / 2));
      }
    }
    // Linea de "ahora".
    canvas.drawLine(
      Offset(size.width * 0.82, 0),
      Offset(size.width * 0.82, size.height),
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );

    final path = Path();
    var drawing = false;
    Offset? last;
    for (final (time, midi) in trail) {
      if (time < now - window) continue;
      if (midi == null) {
        drawing = false;
        continue;
      }
      final point = Offset(x(time), y(midi).clamp(4.0, size.height - 4));
      if (drawing) {
        path.lineTo(point.dx, point.dy);
      } else {
        path.moveTo(point.dx, point.dy);
        drawing = true;
      }
      last = point;
    }
    final rect = Offset.zero & size;
    final shader = const LinearGradient(colors: [AppColors.violet, AppColors.pink, AppColors.aqua]).createShader(rect);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = shader
        ..color = Colors.white.withValues(alpha: 0.18),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = shader,
    );
    final latest = trail.isEmpty ? null : trail.last;
    if (last != null && latest?.$2 != null) {
      canvas.drawCircle(last, 12, Paint()..color = AppColors.aqua.withValues(alpha: 0.25));
      canvas.drawCircle(last, 5.5, Paint()..color = Colors.white);
      final label = TextPainter(
        text: TextSpan(
          text: noteWithOctave(latest!.$2!.round()),
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(last.dx + 14, last.dy - label.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _VoiceTrailPainter oldDelegate) => true;
}

class _KaraokeSummary extends StatelessWidget {
  const _KaraokeSummary({
    required this.percent,
    required this.notesHit,
    required this.notesTotal,
    required this.onAgain,
  });
  final int percent;
  final int notesHit;
  final int notesTotal;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.55),
      child: Center(
        child: FadeSlideIn(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: PremiumCard(
              elevated: true,
              halo: true,
              accent: AppColors.pink,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _MaybeWatermark(large: true),
                  const SizedBox(height: AppSpacing.md),
                  StarRating(
                    stars: KaraokeScoring.starsFor(notesTotal > 0 ? notesHit / notesTotal * 100 : percent.toDouble()),
                    size: 22,
                    delay: const Duration(milliseconds: 400),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (notesTotal > 0) ...[
                    CountUpNumber(
                      value: (notesHit / notesTotal * 100).round(),
                      suffix: '%',
                      style: AppTypography.statNumber(size: 56, color: Colors.white),
                    ),
                    Text(t('{hit} de {total} notas afinadas', {'hit': notesHit, 'total': notesTotal}), style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 6),
                    Text(t('{p}% de la letra cantada', {'p': percent}), style: Theme.of(context).textTheme.bodySmall),
                  ] else ...[
                    CountUpNumber(
                      value: percent,
                      suffix: '%',
                      style: AppTypography.statNumber(size: 56, color: Colors.white),
                    ),
                    Text(t('de la letra cantada'), style: Theme.of(context).textTheme.bodyMedium),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  GradientButton(label: t('OTRA VEZ'), icon: Icons.mic, onPressed: onAgain),
                  TextButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(t('Volver'))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
