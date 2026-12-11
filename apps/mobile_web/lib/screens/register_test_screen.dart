import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/microphone_access.dart';
import '../services/piano_player.dart';
import '../services/record_microphone_manager.dart';
import '../services/singer_info_store.dart';
import '../services/voice_profile_store.dart';
import '../widgets/melody_lane.dart' show solfegeName, noteColor;
import '../widgets/voice_classification_view.dart';
import 'vocal_range_result_screen.dart';

const _listenColor = Color(0xFF8FB8FF);
const _singColor = Color(0xFFFFC46B);

SirenAnalysis? _analyze((Float32List, int) input) => analyzeSiren(input.$1, input.$2);

/// Prueba de passaggio y tesitura, como la haria un profesor de canto:
///  1. Sirena en "u" de grave a agudo y vuelta: donde cambia el registro
///     (el passaggio) y el rango real.
///  2. Una frase corta en 4 tonos (primero la escuchás, despues la cantás):
///     en cual la voz esta mas comoda (la tesitura).
/// Todo se compara con tu propia voz en la misma grabacion, asi el
/// microfono del celular no cambia el resultado.
class RegisterTestScreen extends StatefulWidget {
  const RegisterTestScreen({
    super.key,
    this.authService,
    this.repositories,
    this.rangeNotes,
    this.speech,
    this.rangeResult,
    this.pitchAccuracy,
    this.stability,
    this.lowestHz,
    this.highestHz,
    this.guest = false,
    this.guestMale,
  });

  /// Voz de otra persona: se usa SU sexo y no se guarda nada.
  final bool guest;
  final bool? guestMale;

  final AuthService? authService;
  final AppRepositories? repositories;

  /// Datos de los pasos anteriores de "Descubrí tu voz" (habla y prueba de
  /// rango). Con ellos este es el paso final y el resultado los combina.
  final List<SungNote>? rangeNotes;
  final SpeechAnalysisResult? speech;
  final VocalRangeResult? rangeResult;
  final double? pitchAccuracy;
  final double? stability;
  final double? lowestHz;
  final double? highestHz;

  @override
  State<RegisterTestScreen> createState() => _RegisterTestScreenState();
}

enum _Step { intro, siren, analyzing, tessitura, result, failed }

class _RegisterTestScreenState extends State<RegisterTestScreen> {
  static const _sirenSeconds = 11;
  static const _noteMs = 650;
  static const _phrase = [0, 2, 4, 2, 0];

  final _mic = RecordMicrophoneManager();
  final _piano = PianoPlayer();
  late final _tracker = LivePitchTracker.forVocalRange(sampleRate: _mic.sampleRate);
  StreamSubscription<Float32List>? _sub;

  _Step _step = _Step.intro;
  final _chunks = <Float32List>[];
  final _trace = ValueNotifier<List<double?>>([]);
  final _live = ValueNotifier<double?>(null);
  double _sirenProgress = 0;
  Timer? _timer;

  SirenAnalysis? _siren;
  List<int> _roots = const [];
  int _trial = 0;
  bool _listening = true;
  int? _noteIndex;
  final _trials = <TessituraTrial>[];

  // Lecturas de la frase en curso: (indice de nota, midi, rms).
  final _phraseReadings = <(int, double, double)>[];

  VoiceClassification? _result;
  NoteSpan? _tessitura;
  int? _passaggio;

  bool get _flow => widget.rangeResult != null && widget.rangeNotes != null;

  @override
  void dispose() {
    _timer?.cancel();
    _sub?.cancel();
    _mic.dispose();
    _piano.dispose();
    _trace.dispose();
    _live.dispose();
    super.dispose();
  }

  void _onAudio(Float32List chunk) {
    if (_step == _Step.siren) _chunks.add(Float32List.fromList(chunk));
    final readings = _tracker.add(chunk);
    final cur = _tracker.current;
    _live.value = cur;
    if (_step == _Step.siren) {
      _trace.value = [..._trace.value, for (final r in readings) r.midi];
    } else if (_step == _Step.tessitura && !_listening && _noteIndex != null) {
      final target = _roots[_trial] + _phrase[_noteIndex!];
      for (final r in readings) {
        _phraseReadings.add((_noteIndex!, NoteJudge.foldToTarget(r.midi, target), r.rms));
      }
    }
  }

  Future<void> _startSiren() async {
    if (!await ensureMicrophoneAccess(context)) return;
    await _mic.start();
    _sub = _mic.audioStream.listen(_onAudio);
    _chunks.clear();
    _trace.value = [];
    setState(() {
      _step = _Step.siren;
      _sirenProgress = 0;
    });
    final started = DateTime.now();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      final p = DateTime.now().difference(started).inMilliseconds / (_sirenSeconds * 1000);
      if (!mounted) return t.cancel();
      setState(() => _sirenProgress = p.clamp(0.0, 1.0));
      if (p >= 1) {
        t.cancel();
        _finishSiren();
      }
    });
  }

  Future<void> _finishSiren() async {
    setState(() => _step = _Step.analyzing);
    final total = _chunks.fold<int>(0, (a, c) => a + c.length);
    final audio = Float32List(total);
    var o = 0;
    for (final c in _chunks) {
      audio.setAll(o, c);
      o += c.length;
    }
    _chunks.clear();
    final siren = await compute(_analyze, (audio, _mic.sampleRate));
    if (!mounted) return;
    if (siren == null) {
      setState(() => _step = _Step.failed);
      return;
    }
    _siren = siren;
    final male = widget.guest ? widget.guestMale : (await SingerInfoStore.load())?.isMale;
    // El quiebre solo cuenta si es claro y cae donde puede estar el
    // passaggio de una voz de ese sexo (si no, un ruido decidia todo).
    final p = siren.passaggio;
    final window = male == true ? (55, 70) : (male == false ? (59, 74) : (55, 74));
    _passaggio = p != null && siren.breakStrength >= 1.5 && p >= window.$1 && p <= window.$2 ? p : null;
    // Tonos de la frase: dentro del rango con voz plena (la prueba de
    // rango), no del de la sirena (que incluye el falsete).
    var lo = siren.lowMidi + 2;
    var hi = math.max(lo, siren.highMidi - 6);
    final range = widget.rangeNotes;
    if (range != null && range.length >= 2) {
      final ms = [for (final n in range) n.midi];
      lo = ms.reduce(math.min) + 2;
      hi = math.max(lo, ms.reduce(math.max) - 6);
    } else if (male == true && _passaggio != null) {
      hi = math.max(lo, math.min(hi, _passaggio! - 2));
    }
    final n = hi - lo >= 9 ? 4 : (hi - lo >= 4 ? 3 : 2);
    _roots = [for (var i = 0; i < n; i++) (lo + (hi - lo) * i / (n - 1)).round()];
    PianoPlayer.preload([for (final r in _roots) for (final s in _phrase) r + s]);
    await _runTessitura();
  }

  Future<void> _runTessitura() async {
    for (var i = 0; i < _roots.length; i++) {
      if (!mounted) return;
      setState(() {
        _step = _Step.tessitura;
        _trial = i;
        _listening = true;
        _noteIndex = null;
      });
      await Future.delayed(const Duration(milliseconds: 700));
      // 1) Escuchá.
      for (var k = 0; k < _phrase.length; k++) {
        if (!mounted) return;
        setState(() => _noteIndex = k);
        unawaited(_piano.play(_roots[i] + _phrase[k], volume: 0.85, stopAfter: const Duration(milliseconds: _noteMs)));
        await Future.delayed(const Duration(milliseconds: _noteMs));
      }
      if (!mounted) return;
      setState(() {
        _listening = false;
        _noteIndex = null;
      });
      await Future.delayed(const Duration(milliseconds: 900));
      // 2) Ahora vos.
      _phraseReadings.clear();
      for (var k = 0; k < _phrase.length; k++) {
        if (!mounted) return;
        setState(() => _noteIndex = k);
        await Future.delayed(const Duration(milliseconds: _noteMs + 100));
      }
      _trials.add(_measureTrial(_roots[i]));
    }
    await _finish();
  }

  TessituraTrial _measureTrial(int root) {
    var inTune = 0, total = 0;
    final cents = <double>[];
    var loud = 0.0;
    for (final (k, midi, rms) in _phraseReadings) {
      final target = root + _phrase[k];
      final d = (midi - target) * 100;
      total++;
      loud += rms;
      if (d.abs() <= 50) {
        inTune++;
        cents.add(d);
      }
    }
    double stability = 0;
    if (cents.length >= 3) {
      final mean = cents.reduce((a, b) => a + b) / cents.length;
      final sd = math.sqrt(cents.map((c) => (c - mean) * (c - mean)).reduce((a, b) => a + b) / cents.length);
      stability = (1 - sd / 40).clamp(0.0, 1.0);
    }
    // Lecturas esperadas: ~43 por segundo durante la frase.
    final expected = _phrase.length * (_noteMs + 100) / 1000 * _tracker.readingsPerSecond;
    return TessituraTrial(
      root: root,
      inTune: (inTune / expected).clamp(0.0, 1.0),
      stability: stability,
      loudness: total == 0 ? 0 : loud / total,
    );
  }

  Future<void> _finish({bool skipped = false}) async {
    _timer?.cancel();
    await _sub?.cancel();
    await _mic.stop();
    final siren = _siren;
    final tess = skipped ? null : estimateTessitura(_trials);
    final stored = widget.guest ? null : await VoiceProfileStore.load();
    final singer = widget.guest ? null : await SingerInfoStore.load();
    final speech = widget.speech;
    // Notas con voz plena: las de la prueba de rango (notas sostenidas, lo
    // mas confiable); sin ella, o si ese rango salio muy corto, las de la
    // sirena (que recorre toda la voz).
    final range = widget.rangeNotes;
    int span(List<SungNote> n) => n.map((x) => x.midi).reduce(math.max) - n.map((x) => x.midi).reduce(math.min);
    final useRange = range != null && range.isNotEmpty && (span(range) >= minSungSpan || siren == null);
    final notes = useRange ? range : (siren?.notes ?? range ?? const <SungNote>[]);
    final c = classifyVoice(
      speakingF0Hz: speech?.medianFrequencyHz ?? speech?.meanFrequencyHz ?? stored?.speakingF0Hz,
      formant1Hz: speech?.formant1Hz,
      formant2Hz: speech?.formant2Hz,
      speechTimbre: speech?.timbre,
      formantDispersionHz: speech?.formantDispersionHz ?? stored?.dispersionHz,
      speechQuality: speech?.quality ?? 1,
      isMale: widget.guest ? widget.guestMale : singer?.isMale,
      age: singer?.age,
      voiceInconsistent: speech?.issues.contains(SpeechIssue.inconsistentVoice) ?? false,
      notes: notes,
      measuredPassaggio: skipped ? null : _passaggio,
      measuredTessitura: tess,
    );
    if (!widget.guest) {
      await VoiceProfileStore.save(c);
      final user = widget.authService?.currentUser;
      if (user != null && widget.repositories != null) {
        try {
          await widget.repositories!.voiceType.save(
            userId: user.id,
            estimatedType: c.family,
            basis: c.fromSinging ? EstimateBasis.combinado : EstimateBasis.habla,
          );
        } catch (_) {}
      }
    }
    if (!mounted) return;
    if (_flow) {
      // Paso final de "Descubrí tu voz": un solo resultado con todo.
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => VocalRangeResultScreen(
            result: widget.rangeResult!,
            classification: c,
            pitchAccuracy: widget.pitchAccuracy,
            stability: widget.stability,
            lowestHz: widget.lowestHz,
            highestHz: widget.highestHz,
            guest: widget.guest,
          ),
        ),
      );
      return;
    }
    setState(() {
      _result = c;
      _tessitura = tess;
      _step = _Step.result;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AuroraScaffold(
      title: _flow ? t('Último paso') : t('Passaggio y tesitura'),
      eyebrow: _flow ? t('Descubrí tu voz · 3 de 3') : t('Prueba de precisión'),
      accent: _step == _Step.tessitura && !_listening ? _singColor : _listenColor,
      body: SafeArea(
        top: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 400),
          child: switch (_step) {
            _Step.intro => _intro(context),
            _Step.siren => _sirenView(context),
            _Step.analyzing => _busy(context, t('Buscando tu passaggio...')),
            _Step.tessitura => _tessituraView(context),
            _Step.result => _resultView(context),
            _Step.failed => _failedView(context),
          },
        ),
      ),
    );
  }

  Widget _intro(BuildContext context) {
    Widget item(IconData icon, Color c, String title, String text) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: PremiumCard(
        accent: c,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: c, size: 28),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(text, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return ListView(
      key: const ValueKey('intro'),
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
      children: [
        FadeSlideIn(
          child: Text(
            _flow
                ? t('Último paso para que el resultado sea preciso: así clasifica un profesor de canto, por dónde cambia tu voz al subir y en qué zona cantás cómodo. Tarda 1 minuto.')
                : t('Así clasifica un profesor de canto: por dónde cambia tu voz al subir y en qué zona cantás cómodo. Tarda 1 minuto.'),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FadeSlideIn(
          delay: const Duration(milliseconds: 60),
          child: item(
            Icons.trending_up,
            _listenColor,
            t('1 · La sirena'),
            t('Con la boca en «U», deslizá la voz desde tu nota más grave hasta la más aguda y volvé a bajar, despacio, como una sirena. Si la voz se quiebra, seguí: ese quiebre es justo lo que buscamos.'),
          ),
        ),
        FadeSlideIn(
          delay: const Duration(milliseconds: 120),
          child: item(
            Icons.mic_none,
            _singColor,
            t('2 · Tu zona cómoda'),
            t('Vas a escuchar una frase corta en 4 tonos. Primero escuchala y después repetila. Cantá con tu voz natural, sin forzar.'),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        FadeSlideIn(
          delay: const Duration(milliseconds: 180),
          child: GradientButton(label: t('EMPEZAR LA SIRENA'), icon: Icons.mic, onPressed: _startSiren),
        ),
        if (_flow)
          TextButton(
            onPressed: () => _finish(skipped: true),
            child: Text(t('Saltar este paso y ver mi resultado')),
          ),
      ],
    );
  }

  Widget _sirenView(BuildContext context) {
    final secondsLeft = (_sirenSeconds * (1 - _sirenProgress)).ceil();
    final goingUp = _sirenProgress < 0.55;
    return Padding(
      key: const ValueKey('siren'),
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
      child: Column(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Text(
              goingUp ? t('Subí despacio en «U»… ↑') : t('Ahora bajá despacio… ↓'),
              key: ValueKey(goingUp),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            t('Si la voz se quiebra, seguí igual'),
            style: AppTypography.mono(size: 10.5, color: AppColors.textSecondary, letterSpacing: 1.2),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF14123A), Color(0xFF0A0A1E)],
                ),
                border: Border.all(color: _listenColor.withValues(alpha: 0.3)),
              ),
              child: ValueListenableBuilder<List<double?>>(
                valueListenable: _trace,
                builder: (context, trace, _) => CustomPaint(
                  painter: _SirenPainter(trace, _tracker.readingsPerSecond * _sirenSeconds),
                  size: Size.infinite,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ValueListenableBuilder<double?>(
            valueListenable: _live,
            builder: (context, m, _) => Text(
              m == null ? '—' : '${solfegeName(m.round())} · ${midiToNoteName(m.round())}',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                color: m == null ? AppColors.textTertiary : noteColor(m.round()),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: _sirenProgress,
              minHeight: 5,
              color: _listenColor,
              backgroundColor: AppColors.outline,
            ),
          ),
          const SizedBox(height: 6),
          Text('$secondsLeft s', style: AppTypography.mono(size: 10, color: AppColors.textTertiary)),
        ],
      ),
    );
  }

  Widget _tessituraView(BuildContext context) {
    final root = _roots[_trial];
    final color = _listening ? _listenColor : _singColor;
    return Padding(
      key: const ValueKey('tess'),
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
      child: Column(
        children: [
          Text(
            t('TONO {i} DE {n}', {'i': _trial + 1, 'n': _roots.length}),
            style: AppTypography.mono(size: 10, color: AppColors.textSecondary, letterSpacing: 2),
          ),
          const SizedBox(height: AppSpacing.sm),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: child)),
            child: Column(
              key: ValueKey(_listening),
              children: [
                Icon(_listening ? Icons.mic_none : Icons.mic, color: color, size: 34),
                Text(
                  _listening ? t('ESCUCHÁ') : t('¡AHORA VOS!'),
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    shadows: [Shadow(color: color, blurRadius: 22)],
                  ),
                ),
                Text(
                  _listening ? t('No cantes todavía') : t('Repetí la frase en «A», con tu voz natural'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var k = 0; k < _phrase.length; k++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 5),
                  width: k == _noteIndex ? 58 : 46,
                  height: k == _noteIndex ? 58 : 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: noteColor(root + _phrase[k]).withValues(alpha: k == _noteIndex ? 0.95 : 0.18),
                    boxShadow: k == _noteIndex
                        ? [BoxShadow(color: noteColor(root + _phrase[k]), blurRadius: 22)]
                        : null,
                  ),
                  child: Text(
                    solfegeName(root + _phrase[k]),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: k == _noteIndex ? const Color(0xFF12081C) : Colors.white70,
                    ),
                  ),
                ),
            ],
          ),
          const Spacer(),
          ValueListenableBuilder<double?>(
            valueListenable: _live,
            builder: (context, m, _) => PianoKeyboard(
              startMidi: ((root - 5) ~/ 12) * 12,
              endMidi: ((root - 5) ~/ 12) * 12 + 24,
              targetMidi: _noteIndex == null ? null : root + _phrase[_noteIndex!],
              activeMidi: !_listening && m != null ? m.round() : null,
              showRangeMarkers: false,
              height: 96,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: (_trial + (_listening ? 0.25 : 0.75)) / _roots.length,
              minHeight: 5,
              color: color,
              backgroundColor: AppColors.outline,
            ),
          ),
        ],
      ),
    );
  }

  Widget _busy(BuildContext context, String text) => Center(
    key: ValueKey(text),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: AppSpacing.md),
        Text(text, style: Theme.of(context).textTheme.bodyLarge),
      ],
    ),
  );

  Widget _failedView(BuildContext context) => Center(
    key: const ValueKey('failed'),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.mic_off, size: 40, color: AppColors.warning),
          const SizedBox(height: AppSpacing.md),
          Text(
            t('No se escuchó una sirena completa. Probá de nuevo: más cerca del celular y recorriendo de tu nota más grave a la más aguda.'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          if (_flow)
            TextButton(
              onPressed: () => _finish(skipped: true),
              child: Text(t('Saltar este paso y ver mi resultado')),
            ),
          GradientButton(
            label: t('PROBAR DE NUEVO'),
            icon: Icons.refresh,
            onPressed: () async {
              await _sub?.cancel();
              await _mic.stop();
              _trials.clear();
              await _startSiren();
            },
          ),
        ],
      ),
    ),
  );

  Widget _resultView(BuildContext context) {
    final c = _result!;
    final siren = _siren!;
    final tess = _tessitura;
    Widget row(String label, String value, Color color) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: Theme.of(context).textTheme.bodyMedium)),
          Text(value, style: AppTypography.statNumber(size: 18, color: color)),
        ],
      ),
    );
    return ListView(
      key: const ValueKey('result'),
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
      children: [
        FadeSlideIn(child: ClassificationHeader(result: c)),
        const SizedBox(height: AppSpacing.md),
        FadeSlideIn(
          delay: const Duration(milliseconds: 40),
          child: VoiceReliabilityCard(
            result: c,
            noteAccuracy: widget.pitchAccuracy,
            lowMidi: widget.rangeResult?.lowestNoteMidi,
            highMidi: widget.rangeResult?.highestNoteMidi,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FadeSlideIn(
          delay: const Duration(milliseconds: 80),
          child: PremiumCard(
            elevated: true,
            accent: _singColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('LO QUE MEDIMOS'), style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary)),
                const SizedBox(height: AppSpacing.sm),
                row(
                  t('Passaggio (donde cambia tu voz)'),
                  _passaggio == null ? t('no se notó') : midiToNoteName(_passaggio!),
                  _listenColor,
                ),
                row(
                  t('Tesitura cómoda'),
                  tess == null ? '—' : '${midiToNoteName(tess.low)} – ${midiToNoteName(tess.high)}',
                  _singColor,
                ),
                row(
                  t('Rango de la sirena'),
                  '${midiToNoteName(siren.lowMidi)} – ${midiToNoteName(siren.highMidi)}',
                  AppColors.aqua,
                ),
                if (_passaggio == null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    t('No se notó un cambio claro de registro: el resultado usa tu tesitura y tu rango. Si querés más precisión, repetí la sirena subiendo hasta donde la voz cambie.'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        FadeSlideIn(delay: const Duration(milliseconds: 140), child: RegisterTable(result: c)),
        Center(
          child: CopyMeasurementButton(report: measurementReport(c, low: siren.lowMidi, high: siren.highMidi)),
        ),
        const SizedBox(height: AppSpacing.md),
        GradientButton(label: t('LISTO'), onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// La sirena dibujada en vivo: tu voz como estela de luz que sube y baja.
class _SirenPainter extends CustomPainter {
  _SirenPainter(this.trace, this.expected);
  final List<double?> trace;
  final double expected;

  @override
  void paint(Canvas canvas, Size size) {
    const lo = 36.0, hi = 86.0;
    double y(double m) => size.height - 12 - (m.clamp(lo, hi) - lo) / (hi - lo) * (size.height - 24);
    // Guias de octava.
    final grid = Paint()..color = Colors.white.withValues(alpha: 0.06);
    for (var m = 36; m <= 84; m += 12) {
      final yy = y(m.toDouble());
      canvas.drawLine(Offset(0, yy), Offset(size.width, yy), grid);
      final tp = TextPainter(
        text: TextSpan(text: 'DO${m ~/ 12 - 1}', style: const TextStyle(fontSize: 9, color: Colors.white38)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(6, yy - 12));
    }
    if (trace.length < 2) return;
    Offset? prev;
    for (var i = 0; i < trace.length; i++) {
      final m = trace[i];
      if (m == null) {
        prev = null;
        continue;
      }
      final p = Offset(i / expected * size.width, y(m));
      if (prev != null && (p.dy - prev.dy).abs() < size.height * 0.25) {
        final c = noteColor(m.round());
        final f = i / trace.length;
        canvas.drawLine(
          prev,
          p,
          Paint()
            ..color = c.withValues(alpha: 0.25 * f)
            ..strokeWidth = 9
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawLine(
          prev,
          p,
          Paint()
            ..color = Color.lerp(c, Colors.white, 0.5)!
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round,
        );
      }
      prev = p;
    }
    if (prev != null) {
      canvas.drawCircle(
        prev,
        16,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.white.withValues(alpha: 0.8), Colors.white.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: prev, radius: 16)),
      );
      canvas.drawCircle(prev, 4, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_SirenPainter old) => old.trace.length != trace.length;
}
