import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

import '../services/voice_profile_store.dart';
import '../widgets/voice_classification_view.dart';
import '../widgets/voice_feedback_card.dart';
import 'voice_encyclopedia_screen.dart';

/// Resultado de la prueba de rango: tipo y subtipo de voz con su
/// confianza, rango, tesitura, registros (pecho/mixta/cabeza) en el
/// piano, afinacion/estabilidad medidas, timbre y subtipos afines.
class VocalRangeResultScreen extends StatelessWidget {
  const VocalRangeResultScreen({
    super.key,
    required this.result,
    this.classification,
    this.pitchAccuracy,
    this.stability,
    this.lowestHz,
    this.highestHz,
    this.title,
    this.onDone,
    this.guest = false,
  });

  /// Resultado de otra persona: no se compara con tu perfil ni se guarda.
  final bool guest;

  final VocalRangeResult result;

  /// Nombre del alumno cuando la prueba fue para su carpeta (Pro).
  final String? title;

  /// Que hacer al tocar LISTO (por defecto, volver al inicio).
  final void Function(BuildContext)? onDone;

  /// Clasificacion completa de la prueba. Si falta (resultados viejos), se
  /// estima solo con el rango.
  final VoiceClassification? classification;

  /// Promedios reales (0-100) medidos durante la prueba; null si no hubo
  /// datos suficientes (en ese caso no se muestra el bloque).
  final double? pitchAccuracy;
  final double? stability;

  /// Frecuencias medidas de los extremos (si no, las de las notas).
  final double? lowestHz;
  final double? highestHz;

  @override
  Widget build(BuildContext context) {
    final c =
        classification ??
        classifyVoice(
          notes: [
            for (var m = result.lowestNoteMidi; m <= result.highestNoteMidi; m++)
              SungNote(midi: m, accuracy: 80, stability: 80),
          ],
        );
    var start = result.lowestNoteMidi < 37 ? result.lowestNoteMidi - 1 : 36;
    var end = result.highestNoteMidi > 83 ? result.highestNoteMidi + 1 : 84;
    start -= start % 12;
    end += (12 - end % 12) % 12;
    final zones = registerZones(c);

    return AuroraScaffold(
      title: title ?? (guest ? t('Su voz') : t('Tu voz')),
      eyebrow: t('Resultado'),
      accent: AppColors.blueViolet,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
        children: [
          const FadeSlideIn(
            child: Center(
              child: AuroraIconCore(size: 70, outerSize: 150, child: Icon(Icons.mic, size: 30, color: Colors.white)),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FadeSlideIn(
            delay: const Duration(milliseconds: 60),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClassificationHeader(result: c),
                if (title == null && !guest) VoiceConsensusNote(result: c),
                if (title == null) ...[
                  const SizedBox(height: AppSpacing.md),
                  VoiceReliabilityCard(
                    guest: guest,
                    result: c,
                    noteAccuracy: pitchAccuracy,
                    lowMidi: result.lowestNoteMidi,
                    highMidi: result.highestNoteMidi,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FadeSlideIn(
            delay: const Duration(milliseconds: 120),
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: RichText(
                    text: TextSpan(
                      style: Theme.of(context).textTheme.displayMedium,
                      children: [
                        TextSpan(
                          text: midiToNoteName(result.lowestNoteMidi),
                          style: const TextStyle(color: AppColors.flat),
                        ),
                        const TextSpan(text: ' — '),
                        TextSpan(
                          text: midiToNoteName(result.highestNoteMidi),
                          style: const TextStyle(color: AppColors.sharp),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${t('Rango vocal')} · ', style: Theme.of(context).textTheme.bodySmall),
                    CountUpNumber(
                      value: result.rangeSemitones,
                      style: Theme.of(context).textTheme.bodySmall,
                      delay: const Duration(milliseconds: 300),
                    ),
                    Text(' ${t('semitonos')}', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FadeSlideIn(
            delay: const Duration(milliseconds: 180),
            child: PianoKeyboard(
              lowestMidi: result.lowestNoteMidi,
              highestMidi: result.highestNoteMidi,
              startMidi: start,
              endMidi: end,
              zones: zones,
              height: zones.isEmpty ? 130 : 154,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FadeSlideIn(
            delay: const Duration(milliseconds: 200),
            child: _RangeNumbers(
              summary: VocalRangeSummary(
                lowestMidi: result.lowestNoteMidi,
                highestMidi: result.highestNoteMidi,
                lowestHz: lowestHz,
                highestHz: highestHz,
              ),
              classification: c,
            ),
          ),
          if (pitchAccuracy != null) ...[
            const SizedBox(height: AppSpacing.lg),
            FadeSlideIn(
              delay: const Duration(milliseconds: 220),
              child: _MeasuredStats(pitchAccuracy: pitchAccuracy!, stability: stability),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          FadeSlideIn(
            delay: const Duration(milliseconds: 260),
            child: RegisterTable(result: c),
          ),
          const SizedBox(height: AppSpacing.md),
          FadeSlideIn(
            delay: const Duration(milliseconds: 300),
            child: TimbreMeters(result: c),
          ),
          const SizedBox(height: AppSpacing.md),
          FadeSlideIn(
            delay: const Duration(milliseconds: 340),
            child: SubtypeRankingCard(
              result: c,
              onOpenEncyclopedia: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => VoiceEncyclopediaScreen(highlight: {for (final (name, _) in c.subtypeRanking) name}),
                ),
              ),
            ),
          ),
          Center(
            child: CopyMeasurementButton(
              report: measurementReport(c, low: result.lowestNoteMidi, high: result.highestNoteMidi),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          VoiceFeedbackCard(
            result: c,
            report: measurementReport(c, low: result.lowestNoteMidi, high: result.highestNoteMidi),
            student: guest ? t('Otra persona') : title,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            guest
                ? t('Es el resultado de otra persona: no se guardó en tu perfil ni cambia tu tipo de voz.')
                : title != null
                ? t('Quedó guardado en la carpeta de {name}. Repetí la prueba cada tanto para ver si mejora.', {'name': title})
                : t('Tu voz puede cambiar con la práctica: repetí la prueba cada tanto para ver cómo evoluciona.'),
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xl),
          GradientButton(
            label: t('LISTO'),
            onPressed: () => onDone != null ? onDone!(context) : Navigator.of(context).popUntil((r) => r.isFirst),
          ),
        ],
      ),
    );
  }
}

/// Rango tipico de repertorio de cada familia (MIDI), igual que la tabla
/// del clasificador: Bajo Mi2-Mi4, Baritono Sol2-La♭4, Tenor Do3-Do5,
/// Contralto Fa3-Fa5, Mezzo La3-La5, Soprano Do4-Do6.
const _typicalRange = {
  VoiceType.bajo: (40, 64),
  VoiceType.baritono: (43, 68),
  VoiceType.tenor: (48, 72),
  VoiceType.contralto: (53, 77),
  VoiceType.mezzosoprano: (57, 81),
  VoiceType.soprano: (60, 84),
};

/// El rango en numeros: notas y Hz de los extremos, semitonos/octavas,
/// tesitura comoda sugerida y si es coherente con el tipo de voz.
class _RangeNumbers extends StatelessWidget {
  const _RangeNumbers({required this.summary, required this.classification});
  final VocalRangeSummary summary;
  final VoiceClassification classification;

  String _consistency() {
    final (fl, fh) = _typicalRange[classification.family]!;
    final low = summary.lowestMidi, high = summary.highestMidi;
    final args = {
      'tipo': voiceTypeLabels[classification.family],
      'a': midiToNoteName(fl),
      'b': midiToNoteName(fh),
    };
    final overlap = math.min(high, fh) - math.max(low, fl);
    if (overlap < math.max(1, high - low) * 0.5) {
      return t(
        'Tu rango no coincide del todo con {tipo} ({a}–{b}): la clasificación también usa tu timbre y tu voz hablada.',
        args,
      );
    }
    if (low < fl - 1 || high > fh + 1) {
      return t('Tu rango llega más allá de lo típico de {tipo} ({a}–{b}).', args);
    }
    if (low <= fl + 3 && high >= fh - 3) {
      return t('Tu rango es coherente con {tipo} (rango típico {a}–{b}).', args);
    }
    return t('Todavía no cubrís todo el rango típico de {tipo} ({a}–{b}): es normal sin entrenamiento.', args);
  }

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final comfy = s.comfortable(measured: classification.tessitura);
    Widget extreme(String label, int midi, double hz, Color color) => Expanded(
      child: Column(
        children: [
          Text(label, style: AppTypography.mono(size: 9, color: AppColors.textTertiary)),
          const SizedBox(height: 4),
          Text(midiToNoteName(midi), style: AppTypography.statNumber(size: 24, color: color)),
          Text('${hz.round()} Hz', style: AppTypography.mono(size: 10, color: AppColors.textSecondary)),
        ],
      ),
    );
    return PremiumCard(
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('TU RANGO EN NÚMEROS'), style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary)),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              extreme(t('MÁS GRAVE'), s.lowestMidi, s.lowestHz, AppColors.flat),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${s.semitones}',
                      style: AppTypography.statNumber(size: 24, color: Colors.white),
                    ),
                    Text(
                      t('{n} semitonos · {o} octavas', {'n': s.semitones, 'o': s.octaves.toStringAsFixed(1)}),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              extreme(t('MÁS AGUDA'), s.highestMidi, s.highestHz, AppColors.sharp),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(child: Text(t('Tesitura cómoda sugerida'), style: Theme.of(context).textTheme.titleSmall)),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '${midiToNoteName(comfy.low)} – ${midiToNoteName(comfy.high)}',
                style: AppTypography.statNumber(size: 18, color: AppColors.aqua),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            t('La zona interior de tu rango: ahí tu voz suena mejor y sin esfuerzo.'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(_consistency(), style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _MeasuredStats extends StatelessWidget {
  const _MeasuredStats({required this.pitchAccuracy, required this.stability});
  final double pitchAccuracy;
  final double? stability;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      elevated: true,
      child: Row(
        children: [
          Expanded(
            child: _StatColumn(label: t('AFINACIÓN'), value: pitchAccuracy),
          ),
          if (stability != null) ...[
            const SizedBox(width: AppSpacing.xl),
            Expanded(
              child: _StatColumn(label: t('ESTABILIDAD'), value: stability!),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.label, required this.value});
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary)),
        const SizedBox(height: AppSpacing.sm),
        CountUpNumber(
          value: value.round(),
          suffix: '%',
          style: AppTypography.statNumber(size: 30),
          delay: const Duration(milliseconds: 400),
        ),
        const SizedBox(height: AppSpacing.sm),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: (value / 100).clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 1400),
          curve: AppMotion.expoOut,
          builder: (context, t, _) => ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: Stack(
              children: [
                Container(height: 5, color: AppColors.outline),
                FractionallySizedBox(
                  widthFactor: t,
                  child: Container(height: 5, decoration: const BoxDecoration(gradient: AppColors.gradientPrimary)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
