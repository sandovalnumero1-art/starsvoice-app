import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';

import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/microphone_access.dart';
import '../services/record_microphone_manager.dart';
import '../services/singer_info_store.dart';
import '../services/students_store.dart';
import '../services/voice_profile_store.dart';
import '../widgets/voice_classification_view.dart';
import '../widgets/voice_feedback_card.dart';
import 'vocal_range_test_screen.dart';
import '../l10n/l10n.dart';

enum _Stage { intro, recording, analyzing, result }

/// Nota detectada en vivo mientras el usuario habla. Cada deteccion crea
/// una instancia nueva a proposito: asi el piano refresca el brillo de la
/// tecla aunque la nota se mantenga.
class _LiveNote {
  const _LiveNote(this.midi, this.hz, this.cents);
  final int midi;
  final double hz;
  final double cents;
}

/// "Vamos a conocer tu voz": graba unos segundos de habla normal, muestra
/// en un piano en vivo que notas vas haciendo, y calcula una estimacion
/// PRELIMINAR del tipo de voz (Etapa 9). Se refina despues con la prueba
/// de rango cantado (Etapa 10-11).
/// Manda el error a Crashlytics (sin romper si Firebase no esta).
Future<void> _report(Object error, StackTrace stack) async {
  try {
    await FirebaseCrashlytics.instance.recordError(error, stack, reason: 'Conoce tu voz');
  } catch (_) {}
}

/// Corre en otro isolate (compute): funcion de nivel superior para no
/// arrastrar el estado de la pantalla (microfono, timers) al otro hilo.
SpeechAnalysisResult? _analyzeSpeech((Float32List, int, Float32List?) input) =>
    VoiceAnalyzer().analyze(input.$1, input.$2, sustainedVowel: input.$3);

class SpeechAnalysisScreen extends StatefulWidget {
  const SpeechAnalysisScreen({super.key, required this.authService, required this.repositories});

  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<SpeechAnalysisScreen> createState() => _SpeechAnalysisScreenState();
}

class _SpeechAnalysisScreenState extends State<SpeechAnalysisScreen> {
  // Dos partes: una frase larga (tono al hablar) y una "aaa" sostenida
  // (timbre / resonancias: con la vocal quieta se miden mucho mejor).
  static const _phraseDuration = Duration(seconds: 8);
  static const _vowelDuration = Duration(milliseconds: 3500);
  static const _recordDuration = Duration(milliseconds: 11500);
  static const _liveWindow = 2048;
  static const _converter = FrequencyToNote();

  /// Una frase distinta por toma: si hace falta grabar mas, se lee otra
  /// (con otras vocales) y se suma a lo ya grabado.
  static const _phrases = [
    '"Hoy quiero aprender a cantar mejor. Me gusta mucho la música."',
    '"Mañana temprano voy a caminar por el parque con mis amigos."',
    '"La luna ilumina el camino y el viento sopla suave sobre el mar."',
  ];

  late final _mic = RecordMicrophoneManager();
  final _liveDetector = PitchDetector(threshold: 0.2, minFrequencyHz: 70, maxFrequencyHz: 600);
  final _harmonics = HarmonicAnalyzer(maxHarmonics: 12);
  final _liveHarmonics = ValueNotifier<List<double>>(const []);
  StreamSubscription<Float32List>? _subscription;
  final _samples = <double>[];
  final _vowelSamples = <double>[];

  /// true durante la segunda parte (la "aaa" sostenida).
  final _vowelPhase = ValueNotifier<bool>(false);
  final _liveBuffer = <double>[];
  final _spokenMidis = <int>[];
  final _level = ValueNotifier<double>(0);
  final _liveNote = ValueNotifier<_LiveNote?>(null);

  /// Segundos de voz con tono claro captados hasta ahora (todas las tomas).
  final _voicedSeconds = ValueNotifier<double>(0);

  /// Consejo en vivo (acercate, alejate, hay ruido...). Null = todo bien.
  final _hint = ValueNotifier<String?>(null);
  final _recentVoiced = <bool>[];
  int _quietVoiced = 0;
  DateTime _hintUntil = DateTime(0);

  /// Toma actual (0 = primera). Cada toma usa otra frase.
  int _take = 0;

  // Diagnostico: distingue "no llega audio" de "llega muy bajo" de "no es voz".
  int _chunkCount = 0;
  double _peakRms = 0;

  _Stage _stage = _Stage.intro;
  SpeechAnalysisResult? _speech;
  VoiceClassification? _classification;

  /// Tu tipo segun tus pruebas cantadas (si ya hiciste alguna): el adelanto
  /// hablado no lo contradice.
  StoredVoiceProfile? _sung;
  StoredSingerInfo? _singer;
  NoteMatch? _meanNote;
  int? _spokenLow;
  int? _spokenHigh;
  String? _error;

  /// true si lo grabado hasta ahora no alcanzo: el boton suma otra toma.
  bool _canContinue = false;

  /// La voz es de otra persona: se clasifica con SU sexo y no toca tu perfil.
  bool _other = false;

  /// Sexo de la otra persona (null = no se sabe).
  bool? _otherMale;

  @override
  void dispose() {
    _subscription?.cancel();
    _mic.dispose();
    _level.dispose();
    _liveNote.dispose();
    _liveHarmonics.dispose();
    _vowelPhase.dispose();
    _voicedSeconds.dispose();
    _hint.dispose();
    super.dispose();
  }

  void _onChunk(Float32List chunk) {
    _chunkCount++;
    final rms = _rms(chunk);
    if (rms > _peakRms) _peakRms = rms;
    _level.value = _micLevel(rms);
    (_vowelPhase.value ? _vowelSamples : _samples).addAll(chunk);

    var clipped = false;
    for (final s in chunk) {
      if (s.abs() >= 0.985) {
        clipped = true;
        break;
      }
    }
    if (clipped) _showHint(t('Muy fuerte: alejá un poco el celular.'));

    _liveBuffer.addAll(chunk);
    if (_liveBuffer.length < _liveWindow) return;
    final newSamples = _liveBuffer.length;
    final window = Float32List.fromList(_liveBuffer.sublist(_liveBuffer.length - _liveWindow));
    _liveBuffer.clear();
    final windowRms = _rms(window);
    if (windowRms < 0.006) return;

    final pitch = _liveDetector.detect(window, _mic.sampleRate);
    final voiced = pitch != null && pitch.clarity >= 0.7;
    _recentVoiced.add(voiced);
    if (_recentVoiced.length > 40) _recentVoiced.removeAt(0);
    if (_recentVoiced.length >= 30 && _recentVoiced.where((v) => v).length < _recentVoiced.length * 0.2) {
      _showHint(t('Hay ruido de fondo: buscá un lugar más silencioso.'));
    }
    if (!voiced) return;
    _voicedSeconds.value += newSamples / _mic.sampleRate;
    _quietVoiced = windowRms < 0.012 ? _quietVoiced + 1 : 0;
    if (_quietVoiced >= 8) _showHint(t('Te escucho bajito: acercá el celular a un palmo de la boca.'));
    if (DateTime.now().isAfter(_hintUntil)) _hint.value = null;
    final match = _converter.convert(pitch.frequencyHz);
    _spokenMidis.add(match.midiNote);
    _liveNote.value = _LiveNote(match.midiNote, pitch.frequencyHz, match.centsOff);
    final timbre = _harmonics.analyzeFrame(window, _mic.sampleRate, pitch.frequencyHz);
    if (timbre != null) _liveHarmonics.value = timbre.amplitudesDb;
  }

  void _showHint(String text) {
    _hint.value = text;
    _hintUntil = DateTime.now().add(const Duration(seconds: 2));
  }

  String _failureMessage() {
    if (_chunkCount == 0) {
      return t(
        'El micrófono no está entregando audio. Cerrá otras apps que lo estén usando '
        '(llamadas, grabadores) y probá de nuevo.',
      );
    }
    if (_peakRms < 0.0005) {
      return t(
        'El micrófono entrega silencio total. Deslizá la barra de arriba del celular '
        'y revisá que "Acceso al micrófono" esté activado; también cerrá apps que lo '
        'estén usando (llamadas, grabadores).',
      );
    }
    if (_peakRms < 0.01) {
      return t(
        'Casi no se escucha nada (volumen muy bajo). Acercá el celular a la boca y '
        'hablá un poco más fuerte.',
      );
    }
    return t(
      'Se escuchó sonido, pero no una voz clara. Probá de nuevo, más cerca del '
      'micrófono y en un lugar más silencioso.',
    );
  }

  /// [keep]: suma una toma nueva (otra frase) a lo ya grabado.
  Future<void> _startRecording({bool keep = false}) async {
    if (!await ensureMicrophoneAccess(context)) return;
    setState(() {
      _stage = _Stage.recording;
      _error = null;
      _canContinue = false;
      if (keep) {
        _take++;
      } else {
        _take = 0;
        _samples.clear();
        _vowelSamples.clear();
        _spokenMidis.clear();
        _voicedSeconds.value = 0;
      }
      _vowelPhase.value = false;
      _liveBuffer.clear();
      _recentVoiced.clear();
      _quietVoiced = 0;
      _hint.value = null;
      _chunkCount = 0;
      _peakRms = 0;
      _liveNote.value = null;
      _liveHarmonics.value = const [];
    });

    try {
      await _mic.start();
      _subscription = _mic.audioStream.listen(_onChunk);
      await Future.delayed(_phraseDuration);
      if (!mounted) return;
      _vowelPhase.value = true;
      await Future.delayed(_vowelDuration);
      await _subscription?.cancel();
      await _mic.stop();
      _level.value = 0;
      _liveNote.value = null;
      if (!mounted) return;

      setState(() => _stage = _Stage.analyzing);
      // Deja pintar el estado "analizando" antes del calculo pesado.
      await Future.delayed(const Duration(milliseconds: 80));

      // F0 de la frase; formantes y armonicos de las vocales estables de la
      // frase MAS la "aaaa" sostenida (la vocal quieta se mide mejor).
      // En otro isolate: el calculo no traba la animacion de la pantalla.
      final phrase = Float32List.fromList(_samples);
      final sampleRate = _mic.sampleRate;
      final vowel = _vowelSamples.length > sampleRate ~/ 2 ? Float32List.fromList(_vowelSamples) : null;
      final result = await compute(_analyzeSpeech, (phrase, sampleRate, vowel));
      if (result == null || !result.isUsable) {
        if (!mounted) return;
        setState(() {
          _stage = _Stage.intro;
          // Hubo algo de voz: se puede sumar otra frase en vez de empezar de cero.
          _canContinue = result != null && _take < _phrases.length * 2;
          _error = result == null
              ? _failureMessage()
              : t(
                  'Necesito un poco más de voz para no equivocarme ({s} de {min} s útiles). '
                  'Leé otra frase y se suma a lo grabado.',
                  {
                    's': result.voicedSeconds.toStringAsFixed(1),
                    'min': VoiceAnalyzer.minVoicedSeconds.toStringAsFixed(1),
                  },
                );
        });
        return;
      }

      final singer = await SingerInfoStore.load();
      _singer = singer;
      final classification = classifyVoice(
        speakingF0Hz: result.medianFrequencyHz ?? result.meanFrequencyHz,
        formant1Hz: result.formant1Hz,
        formant2Hz: result.formant2Hz,
        formantDispersionHz: result.formantDispersionHz,
        speechTimbre: result.timbre,
        speechQuality: result.quality,
        isMale: _other ? _otherMale : singer?.isMale,
        age: _other ? null : singer?.age,
        voiceInconsistent: result.issues.contains(SpeechIssue.inconsistentVoice),
      );
      StoredVoiceProfile? stored;
      if (!_other) {
        final userId = widget.authService.currentUser!.id;
        await widget.repositories.voiceType.save(
          userId: userId,
          estimatedType: classification.family,
          basis: EstimateBasis.habla,
        );
        await VoiceProfileStore.save(classification);
        stored = await VoiceProfileStore.load();
      }

      final sorted = List<int>.from(_spokenMidis)..sort();
      if (!mounted) return;
      setState(() {
        _sung = stored != null && stored.fromSinging && !classification.forcedVoice ? stored : null;
        _speech = result;
        _classification = classification;
        _meanNote = _converter.convert(result.medianFrequencyHz ?? result.meanFrequencyHz);
        if (sorted.length >= 2) {
          _spokenLow = sorted[(sorted.length * 0.1).floor()];
          _spokenHigh = sorted[math.min(sorted.length - 1, (sorted.length * 0.9).floor())];
        }
        _stage = _Stage.result;
      });
    } catch (error, stack) {
      _level.value = 0;
      unawaited(_report(error, stack));
      if (!mounted) return;
      setState(() {
        _stage = _Stage.intro;
        _canContinue = false;
        _error = t('No se pudo grabar. Revisá que StarsVoice tenga permiso de micrófono e intentá de nuevo.');
      });
    }
  }

  /// Frase que se va a leer en la proxima toma.
  int get _nextPhrase => (_canContinue ? _take + 1 : 0) % _phrases.length;

  void _goRangeTest() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => VocalRangeTestScreen(
          authService: widget.authService,
          repositories: widget.repositories,
          speech: _speech,
          // Otra persona: su prueba no se guarda en tu perfil.
          student: _other
              ? Student(id: 'guest', name: t('Otra persona'), gender: _otherMale == null ? null : (_otherMale! ? 'male' : 'female'))
              : null,
          guest: _other,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuroraScaffold(
      title: t('Conoce tu voz'),
      body: Stack(
        children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: _buildStage(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStage(BuildContext context) {
    switch (_stage) {
      case _Stage.intro:
        final start = _canContinue ? () => _startRecording(keep: true) : _startRecording;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_canContinue) ...[
              _WhoseVoice(
                other: _other,
                male: _otherMale,
                onOther: (v) => setState(() => _other = v),
                onMale: (v) => setState(() => _otherMale = v),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            // Lo importante arriba: la frase y el boton grande para empezar.
            FadeSlideIn(
              child: PremiumCard(
                elevated: true,
                halo: true,
                accent: AppColors.violet,
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    children: [
                      Text(
                        t('1. Decí esta frase con tu voz normal:'),
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        '“${t(_phrases[_nextPhrase])}”',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white, height: 1.3),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        t('2. Después sostené una "aaaa" en un tono cómodo, como un suspiro largo.'),
                        style: Theme.of(context).textTheme.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FadeSlideIn(
              delay: const Duration(milliseconds: 80),
              child: _PulseMicButton(label: _canContinue ? t('LEER OTRA FRASE') : t('EMPEZAR'), onTap: start),
            ),
            if (_canContinue) TextButton(onPressed: _startRecording, child: Text(t('Empezar de cero'))),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: AppColors.warning.withValues(alpha: 0.12),
                  border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
                ),
                child: Text(_error!, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            FadeSlideIn(
              delay: const Duration(milliseconds: 140),
              child: PremiumCard(
                accent: AppColors.aqua,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('PARA UN RESULTADO PRECISO'),
                      style: AppTypography.mono(size: 9.5, color: AppColors.aqua),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _Tip(
                      icon: Icons.record_voice_over,
                      text: t('Hablá con tu tono natural, como en una charla: sin impostar ni cantar.'),
                    ),
                    _Tip(
                      icon: Icons.straighten,
                      text: t('Celular a un palmo de la boca (20-30 cm), sin taparle el micrófono.'),
                    ),
                    _Tip(icon: Icons.volume_off, text: t('Lugar silencioso: sin TV, música, ventilador ni otras voces.')),
                    _Tip(icon: Icons.menu_book, text: t('Leé la frase completa, a tu ritmo, sin pausas largas.')),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FadeSlideIn(
              delay: const Duration(milliseconds: 180),
              child: const PianoKeyboard(startMidi: 36, endMidi: 72, height: 80),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              t('Mientras hablás vas a ver tus notas en el piano.'),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
      case _Stage.recording:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ValueListenableBuilder<_LiveNote?>(
              valueListenable: _liveNote,
              builder: (context, note, _) {
                return Column(
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      child: Text(
                        note == null ? '—' : midiToNoteName(note.midi),
                        key: ValueKey(note?.midi),
                        style: Theme.of(context).textTheme.displayLarge?.copyWith(
                          color: note == null ? AppColors.textTertiary : AppColors.aqua,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      note == null
                          ? t('Hablá con tu voz normal')
                          : t('{hz} Hz · {sign}{cents} cents', {
                              'hz': note.hz.round(),
                              'sign': note.cents >= 0 ? '+' : '',
                              'cents': note.cents.round(),
                            }),
                      style: AppTypography.mono(size: 11, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ValueListenableBuilder<bool>(
                      valueListenable: _vowelPhase,
                      builder: (context, vowel, _) => AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: Text(
                          vowel
                              ? t('Ahora sostené una "aaaa" cómoda...')
                              : t(_phrases[_take % _phrases.length]),
                          key: ValueKey(vowel),
                          textAlign: TextAlign.center,
                          style: Theme.of(
                            context,
                          ).textTheme.titleMedium?.copyWith(color: vowel ? AppColors.aqua : AppColors.textPrimary),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            ValueListenableBuilder<String?>(
              valueListenable: _hint,
              builder: (context, hint, _) => AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: hint == null
                    ? const SizedBox(height: 20)
                    : Text(
                        hint,
                        key: ValueKey(hint),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.warning),
                      ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            VoiceWaveform(level: _level, height: 56),
            const SizedBox(height: AppSpacing.xl),
            ValueListenableBuilder<_LiveNote?>(
              valueListenable: _liveNote,
              builder: (context, note, _) =>
                  PianoKeyboard(activeMidi: note?.midi, startMidi: 36, endMidi: 72, height: 120),
            ),
            const SizedBox(height: AppSpacing.lg),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(t('ARMÓNICOS DE TU VOZ'), style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary)),
            ),
            const SizedBox(height: AppSpacing.sm),
            ValueListenableBuilder<List<double>>(
              valueListenable: _liveHarmonics,
              builder: (context, amps, _) => HarmonicSpectrum(amplitudesDb: amps, height: 80),
            ),
            const SizedBox(height: AppSpacing.xl),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: _recordDuration,
              curve: Curves.linear,
              builder: (context, t, _) => ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: LinearProgressIndicator(value: t, minHeight: 4, backgroundColor: AppColors.outline),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(t('Escuchando...'), style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: AppSpacing.md),
            ValueListenableBuilder<double>(
              valueListenable: _voicedSeconds,
              builder: (context, s, _) {
                final done = s >= VoiceAnalyzer.targetVoicedSeconds;
                return Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: LinearProgressIndicator(
                        value: (s / VoiceAnalyzer.targetVoicedSeconds).clamp(0.0, 1.0),
                        minHeight: 6,
                        color: done ? AppColors.aqua : AppColors.violet,
                        backgroundColor: AppColors.outline,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      done
                          ? t('Voz útil suficiente ✓')
                          : t('Voz útil captada: {s} de {total} s', {
                              's': s.toStringAsFixed(1),
                              'total': VoiceAnalyzer.targetVoicedSeconds.toStringAsFixed(1),
                            }),
                      style: AppTypography.mono(size: 10, color: done ? AppColors.aqua : AppColors.textSecondary),
                    ),
                  ],
                );
              },
            ),
          ],
        );
      case _Stage.analyzing:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: AppSpacing.lg),
            Text(t('Analizando tu voz...'), style: Theme.of(context).textTheme.bodyLarge),
          ],
        );
      case _Stage.result:
        final c = _classification!;
        final mean = _meanNote;
        final low = _spokenLow;
        final high = _spokenHigh;
        final pianoStart = ((low ?? 43) < 36 ? (low ?? 43) : 36);
        final pianoEnd = ((high ?? 60) > 71 ? (high ?? 60) + 1 : 72);
        final timbre = _speech?.timbre;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_sung != null)
              FadeSlideIn(child: SungProfileHeader(profile: _sung!, speech: c))
            else ...[
              FadeSlideIn(child: ClassificationHeader(result: c)),
              if (!_other) VoiceConsensusNote(result: c),
              if (!c.forcedVoice) _SpeechZoneNote(result: c),
            ],
            if (!c.forcedVoice) ...[
              const SizedBox(height: AppSpacing.md),
              FadeSlideIn(
                delay: const Duration(milliseconds: 40),
                child: GradientButton(
                  label: _sung != null ? t('REPETIR LA PRUEBA CANTADA') : t('VER MI RESULTADO DEFINITIVO'),
                  icon: Icons.piano,
                  onPressed: _goRangeTest,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            FadeSlideIn(
              delay: const Duration(milliseconds: 60),
              child: ResultReliabilityCard(
                result: c,
                issues: _speech?.issues ?? const [],
                onRecordMore: c.forcedVoice
                    ? () => _startRecording()
                    : c.tentative || (_speech?.quality ?? 1) < 0.6
                    ? () => _startRecording(keep: true)
                    : null,
              ),
            ),
            Center(
              child: CopyMeasurementButton(
                report: measurementReport(c, speech: _speech, gender: _singer?.gender, age: _singer?.age),
              ),
            ),
            if (!_other)
              VoiceFeedbackCard(
                result: c,
                report: measurementReport(c, speech: _speech, gender: _singer?.gender, age: _singer?.age),
              ),
            if (mean != null) ...[
              const SizedBox(height: AppSpacing.sm),
              FadeSlideIn(
                delay: const Duration(milliseconds: 90),
                child: Text(
                  t('Hablás alrededor de {nota} · {hz} Hz', {
                    'nota': midiToNoteName(mean.midiNote),
                    'hz': mean.frequencyHz.round(),
                  }),
                  textAlign: TextAlign.center,
                  style: AppTypography.mono(size: 11, color: AppColors.aqua),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            FadeSlideIn(
              delay: const Duration(milliseconds: 120),
              child: PianoKeyboard(
                lowestMidi: low,
                highestMidi: high,
                activeMidi: mean?.midiNote,
                startMidi: pianoStart - pianoStart % 12,
                endMidi: pianoEnd + (12 - pianoEnd % 12) % 12,
                height: 130,
              ),
            ),
            if (timbre != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FadeSlideIn(
                delay: const Duration(milliseconds: 150),
                child: PremiumCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t('TUS ARMÓNICOS'), style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary)),
                      const SizedBox(height: AppSpacing.md),
                      HarmonicSpectrum(amplitudesDb: timbre.amplitudesDb, height: 90),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        t('H1-H2: {db} dB · {n} armónicos fuertes', {
                          'db': timbre.bestH1H2Db.toStringAsFixed(1),
                          'n': timbre.strongHarmonics,
                        }),
                        style: AppTypography.mono(size: 9.5),
                      ),
                      if (_speech?.tractLengthCm != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          t('Resonancias: F1 {f1} · F2 {f2} Hz · tracto vocal ≈ {cm} cm', {
                            'f1': _speech!.formant1Hz?.round() ?? '-',
                            'f2': _speech!.formant2Hz?.round() ?? '-',
                            'cm': _speech!.tractLengthCm!.toStringAsFixed(1),
                          }),
                          style: AppTypography.mono(size: 9.5),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            FadeSlideIn(
              delay: const Duration(milliseconds: 180),
              child: TimbreMeters(result: c),
            ),
            const SizedBox(height: AppSpacing.md),
            FadeSlideIn(
              delay: const Duration(milliseconds: 210),
              child: Text(
                t(
                  'Esta es una estimación por tu voz hablada. La prueba de rango cantado la confirma y detecta tu '
                  'tesitura, tus registros (pecho, mixta, cabeza) y tu passaggio.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            FadeSlideIn(
              delay: const Duration(milliseconds: 240),
              child: GradientButton(
                label: t('CONTINUAR A PRUEBA DE RANGO'),
                icon: Icons.piano,
                onPressed: _goRangeTest,
              ),
            ),
          ],
        );
    }
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.aqua),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
        ],
      ),
    );
  }
}

double _rms(List<double> samples) {
  if (samples.isEmpty) return 0;
  var sumSquares = 0.0;
  for (final s in samples) {
    sumSquares += s * s;
  }
  return math.sqrt(sumSquares / samples.length);
}

/// Nivel para la onda en pantalla. La voz hablada ronda 0.02-0.1 de RMS;
/// la raiz comprime el rango para que hasta una voz suave se vea.
double _micLevel(double rms) => (math.sqrt(rms) * 2.6).clamp(0.0, 1.0);

/// Boton grande de microfono con ondas que laten: se ve apenas se abre la
/// pantalla.
class _PulseMicButton extends StatefulWidget {
  const _PulseMicButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  State<_PulseMicButton> createState() => _PulseMicButtonState();
}

class _PulseMicButtonState extends State<_PulseMicButton> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();
  bool _down = false;

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 150,
              height: 150,
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (context, child) => CustomPaint(painter: _RingsPainter(_pulse.value), child: child),
                  child: Center(
                    child: AnimatedScale(
                      scale: _down ? 0.92 : 1,
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutBack,
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppColors.gradientPrimary,
                          boxShadow: [
                            BoxShadow(color: AppColors.violet.withValues(alpha: 0.55), blurRadius: 34, spreadRadius: 2),
                            BoxShadow(color: AppColors.aqua.withValues(alpha: 0.25), blurRadius: 60),
                          ],
                        ),
                        child: const Icon(Icons.mic, size: 44, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.label,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(letterSpacing: 3, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tres ondas de colores que salen del microfono, desfasadas.
class _RingsPainter extends CustomPainter {
  _RingsPainter(this.t);
  final double t;

  static const _colors = [AppColors.violet, AppColors.aqua, AppColors.pink];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1.0;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 * (1 - p) + 0.5
        ..color = _colors[i].withValues(alpha: 0.55 * (1 - p));
      canvas.drawCircle(center, 48 + p * 27, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RingsPainter oldDelegate) => oldDelegate.t != t;
}

const _familyNames = {
  VoiceType.bajo: 'Bajo',
  VoiceType.baritono: 'Barítono',
  VoiceType.tenor: 'Tenor',
  VoiceType.contralto: 'Contralto',
  VoiceType.mezzosoprano: 'Mezzosoprano',
  VoiceType.soprano: 'Soprano',
};

/// Hablando no siempre se puede separar un tipo del vecino: si los dos
/// primeros estan cerca, se dice honestamente "entre A y B".
class _SpeechZoneNote extends StatelessWidget {
  const _SpeechZoneNote({required this.result});
  final VoiceClassification result;

  @override
  Widget build(BuildContext context) {
    final r = result.familyRanking;
    if (result.fromSinging || r.length < 2 || r[0].$2 - r[1].$2 >= 0.3) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.blue.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.blue.withValues(alpha: 0.4)),
        ),
        child: Text(
          t('Hablando, tu voz queda entre {a} y {b}. Con la voz hablada no se pueden separar bien: la prueba cantada lo define.', {
            'a': t(_familyNames[r[0].$1]!),
            'b': t(_familyNames[r[1].$1]!),
          }),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}

/// "¿De quién es la voz?": tu voz u otra persona (con su sexo).
class _WhoseVoice extends StatelessWidget {
  const _WhoseVoice({required this.other, required this.male, required this.onOther, required this.onMale});
  final bool other;
  final bool? male;
  final ValueChanged<bool> onOther;
  final ValueChanged<bool?> onMale;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(t('¿DE QUIÉN ES LA VOZ?'), textAlign: TextAlign.center, style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary, letterSpacing: 2)),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            ChoiceChip(label: Text(t('Mi voz')), selected: !other, onSelected: (_) => onOther(false)),
            ChoiceChip(label: Text(t('Otra persona')), selected: other, onSelected: (_) => onOther(true)),
          ],
        ),
        if (other) ...[
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            children: [
              for (final (v, l) in [(false, 'Mujer'), (true, 'Hombre'), (null, 'No sé')])
                ChoiceChip(label: Text(t(l)), selected: male == v, onSelected: (_) => onMale(v)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            t('Su resultado no se guarda en tu perfil ni cambia tu tipo de voz.'),
            textAlign: TextAlign.center,
            style: text.bodySmall,
          ),
        ],
      ],
    );
  }
}
