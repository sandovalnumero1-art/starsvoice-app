import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/l10n.dart';
import '../services/voice_profile_store.dart';
import '../services/voice_reliability.dart';

/// La nota del clasificador trae la nota musical dentro del texto: se
/// traduce con la nota como dato variable.
String _tNote(String note) {
  final m = RegExp(r'^Tenés un registro de cabeza/falsete desarrollado hasta (\S+): ').firstMatch(note);
  if (m == null) return t(note);
  return t(
    'Tenés un registro de cabeza/falsete desarrollado hasta {n}: en ese registro tu tesitura es propia de un contratenor.',
    {'n': m.group(1)},
  );
}

String _span(NoteSpan s) =>
    s.low == s.high ? midiToNoteName(s.low) : '${midiToNoteName(s.low)} – ${midiToNoteName(s.high)}';

/// Encabezado del resultado: subtipo en grande, familia y confianza.
/// Si el tipo de esta prueba no coincide con el de todas tus pruebas, lo
/// muestra: una sola toma puede variar.
class VoiceConsensusNote extends StatefulWidget {
  const VoiceConsensusNote({super.key, required this.result});
  final VoiceClassification result;

  @override
  State<VoiceConsensusNote> createState() => VoiceConsensusNoteState();
}

class VoiceConsensusNoteState extends State<VoiceConsensusNote> {
  StoredVoiceProfile? _profile;
  int _takes = 0;
  VoiceType? _confirmed;

  @override
  void initState() {
    super.initState();
    VoiceProfileStore.changes.addListener(refresh);
    refresh();
  }

  @override
  void dispose() {
    VoiceProfileStore.changes.removeListener(refresh);
    super.dispose();
  }

  Future<void> refresh() async {
    final p = await VoiceProfileStore.load();
    final h = await VoiceProfileStore.history();
    final c = await VoiceProfileStore.confirmed();
    if (!mounted) return;
    setState(() {
      _profile = p;
      _takes = h.length;
      _confirmed = c;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    if (p == null || p.family == widget.result.family || _takes < 2 && _confirmed == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: PremiumCard(
        accent: AppColors.aqua,
        halo: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _confirmed == p.family ? t('TU VOZ · CONFIRMADA POR VOS') : t('TU VOZ · CON TODAS TUS PRUEBAS'),
              style: AppTypography.mono(size: 9.5, color: AppColors.aqua, letterSpacing: 2),
            ),
            const SizedBox(height: 4),
            Text(t(p.subtype), style: AppTypography.serifItalic(size: 30, color: AppColors.textPrimary)),
            const SizedBox(height: 4),
            Text(
              t('Esta prueba dio {x}. Una sola toma puede variar (si no bajaste tanto, voz cansada o tensa); tu tipo sale de todas tus pruebas.', {
                'x': t(widget.result.subtype),
              }),
              style: text.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Donde cae tu voz en la escala de tu sexo (bajo - baritono - tenor o
/// contralto - mezzo - soprano), con un marcador continuo: muestra la logica
/// del resultado (cerca del limite = subtipo del lado de la vecina).
class VoiceScaleBar extends StatelessWidget {
  VoiceScaleBar({super.key, required VoiceClassification result}) : ranking = result.familyRanking;
  const VoiceScaleBar.ranking({super.key, required this.ranking});
  final List<(VoiceType, double)> ranking;

  @override
  Widget build(BuildContext context) {
    final male = ranking.isEmpty ||
        const {VoiceType.bajo, VoiceType.baritono, VoiceType.tenor}.contains(ranking.first.$1);
    final types = male
        ? [VoiceType.bajo, VoiceType.baritono, VoiceType.tenor]
        : [VoiceType.contralto, VoiceType.mezzosoprano, VoiceType.soprano];
    final pos = (voiceAxisPosition(ranking) / 2).clamp(0.0, 1.0);
    final label = AppTypography.mono(size: 9.5, color: AppColors.textSecondary, letterSpacing: 1.2);
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, box) => TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.5, end: pos),
            duration: const Duration(milliseconds: 1200),
            curve: AppMotion.expoOut,
            builder: (context, v, _) => SizedBox(
              height: 26,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.centerLeft,
                children: [
                  Container(
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      gradient: const LinearGradient(colors: [Color(0xFF5A32E0), AppColors.violet, AppColors.aqua]),
                    ),
                  ),
                  for (final x in [0.0, 0.5, 1.0])
                    Positioned(
                      left: x * box.maxWidth - 1,
                      child: Container(width: 2, height: 14, color: Colors.white.withValues(alpha: 0.35)),
                    ),
                  Positioned(
                    left: v * box.maxWidth - 11,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        border: Border.all(color: AppColors.aqua, width: 3),
                        boxShadow: [BoxShadow(color: AppColors.aqua.withValues(alpha: 0.7), blurRadius: 12)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: Text(voiceTypeLabels[types[0]]!.toUpperCase(), style: label)),
            Expanded(child: Text(voiceTypeLabels[types[1]]!.toUpperCase(), style: label, textAlign: TextAlign.center)),
            Expanded(child: Text(voiceTypeLabels[types[2]]!.toUpperCase(), style: label, textAlign: TextAlign.right)),
          ],
        ),
        const SizedBox(height: 2),
        Text(t('Más grave  ←  tu voz  →  más aguda'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary)),
      ],
    );
  }
}

/// Encabezado del adelanto hablado cuando ya hay pruebas cantadas: manda
/// el tipo de las pruebas cantadas (hablando no se separan bien bajo,
/// baritono y tenor) y se muestra lo que dio la grabacion como dato.
class SungProfileHeader extends StatelessWidget {
  const SungProfileHeader({super.key, required this.profile, required this.speech});
  final StoredVoiceProfile profile;
  final VoiceClassification speech;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ranking = <(VoiceType, double)>[
      (profile.family, profile.topProb ?? 0.8),
      if (profile.secondFamily != null && profile.secondFamily != profile.family)
        (profile.secondFamily!, profile.secondProb ?? 0.1),
    ];
    final same = speech.family == profile.family;
    return Column(
      children: [
        AccentTag(label: t('TU VOZ · SEGÚN TUS PRUEBAS CANTADAS')),
        const SizedBox(height: AppSpacing.sm),
        Text(
          t(profile.subtype),
          textAlign: TextAlign.center,
          style: AppTypography.serifItalic(size: 40, color: AppColors.textPrimary),
        ),
        const SizedBox(height: AppSpacing.md),
        VoiceScaleBar.ranking(ranking: ranking),
        const SizedBox(height: AppSpacing.md),
        Text(
          same
              ? t('Tu voz hablada coincide: {x}.', {'x': t(speech.subtype)})
              : t('Esta grabación hablada dio {x}. Hablando no se distinguen bien bajo, barítono y tenor (ni en cantantes profesionales): tu tipo sale de la prueba cantada.', {
                  'x': t(speech.subtype),
                }),
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
      ],
    );
  }
}

class ClassificationHeader extends StatelessWidget {
  const ClassificationHeader({super.key, required this.result});
  final VoiceClassification result;

  @override
  Widget build(BuildContext context) {
    final pct = (result.confidence * 100).round();
    return Column(
      children: [
        AccentTag(label: result.fromSinging ? t('TU VOZ · RESULTADO DEFINITIVO') : t('ADELANTO · POR TU VOZ HABLADA')),
        const SizedBox(height: AppSpacing.md),
        ShimmerText(
          honestLabelFor(result),
          style: Theme.of(context).textTheme.headlineLarge?.copyWith(height: 1.05),
        ),
        if (closeAlternative(result) != null) ...[
          const SizedBox(height: 4),
          Text(
            t('También podría ser {b}', {'b': voiceTypeLabels[closeAlternative(result)]!.toLowerCase()}),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        // Wrap: con nombres largos la etiqueta de confianza baja de linea.
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: 6,
          children: [
            Text(
                t('{tipo} · voz {peso}', {
                  'tipo': voiceTypeLabels[result.family],
                  'peso': t(result.weight.label).toLowerCase(),
                }),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                color: (result.tentative ? AppColors.warning : AppColors.aqua).withValues(alpha: 0.12),
                border: Border.all(color: (result.tentative ? AppColors.warning : AppColors.aqua).withValues(alpha: 0.35)),
              ),
              child: Text(
                t('{pct}% confianza', {'pct': pct}),
                style: AppTypography.mono(size: 9.5, color: result.tentative ? AppColors.warning : AppColors.aqua),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        VoiceScaleBar(result: result),
        if (!result.fromSinging) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            t('Esto es un adelanto. Tu resultado definitivo sale de la prueba cantada (rango, passaggio y tesitura).'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (result.forcedVoice && result.note != null) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              color: AppColors.amber.withValues(alpha: 0.12),
              border: Border.all(color: AppColors.amber.withValues(alpha: 0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.record_voice_over, size: 18, color: AppColors.amber),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(t(result.note!), style: Theme.of(context).textTheme.bodySmall)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Consejo para cada problema de calidad de la grabacion.
String speechIssueTip(SpeechIssue issue) => switch (issue) {
  SpeechIssue.tooShort => t('Se captó poca voz: leé la frase completa, sin pausas largas.'),
  SpeechIssue.tooQuiet => t('El volumen llegó bajo: acercá el celular a un palmo de la boca.'),
  SpeechIssue.noisy => t('Hay ruido de fondo: probá en un lugar más silencioso (sin TV, música ni ventilador).'),
  SpeechIssue.clipping => t('La voz satura el micrófono: alejá un poco el celular o hablá más suave.'),
  SpeechIssue.unstablePitch => t('El tono varió mucho: hablá tranquilo, como en una charla, sin actuar ni cantar.'),
  SpeechIssue.fewVowels => t('Las vocales se midieron poco: estirá un poco más la "aaaa" final.'),
  SpeechIssue.inconsistentVoice => t('Tu voz cambió durante la grabación: parece impostada en una parte. Repetí hablando como siempre.'),
};

/// Que tan seguro es el resultado por habla y que hacer para mejorarlo.
/// Si es tentativo, muestra entre que dos tipos esta la voz en vez de
/// afirmar uno solo.
class ResultReliabilityCard extends StatelessWidget {
  const ResultReliabilityCard({super.key, required this.result, this.issues = const [], this.onRecordMore});
  final VoiceClassification result;
  final List<SpeechIssue> issues;
  final VoidCallback? onRecordMore;

  @override
  Widget build(BuildContext context) {
    final forced = result.forcedVoice;
    final tentative = result.tentative || forced;
    final second = result.familyRanking.length > 1 ? result.familyRanking[1].$1 : null;
    final color = forced ? AppColors.amber : (tentative ? AppColors.warning : AppColors.aqua);
    final String message;
    if (forced) {
      message = t('La app detectó una voz impostada. El resultado se basa en el color real de tu voz, pero para que sea exacto grabá de nuevo hablando como siempre, sin forzar.');
    } else if (tentative && second != null) {
      message = t('Tu voz es {a}, aunque también podría ser {b}. Cantá la prueba de rango (1 minuto) para confirmarlo.', {
        'a': voiceTypeLabels[result.family],
        'b': voiceTypeLabels[second]!.toLowerCase(),
      });
    } else if (result.confidence >= 0.5) {
      message = t('Tono, resonancias y armónicos coinciden: es una estimación sólida para la voz hablada.');
    } else {
      message = t('Las señales coinciden en parte. Grabar otra frase lo hace más preciso.');
    }
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(tentative ? Icons.help_outline : Icons.verified_outlined, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                forced
                    ? t('VOZ IMPOSTADA DETECTADA')
                    : tentative
                    ? t('RESULTADO POCO SEGURO')
                    : t('CONFIANZA DEL RESULTADO'),
                style: AppTypography.mono(size: 9.5, color: color),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: result.confidence.clamp(0.0, 1.0),
              minHeight: 5,
              color: color,
              backgroundColor: AppColors.outline,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(message, style: Theme.of(context).textTheme.bodyMedium),
          for (final issue in issues) ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.tips_and_updates_outlined, size: 14, color: AppColors.warning),
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(speechIssueTip(issue), style: Theme.of(context).textTheme.bodySmall)),
              ],
            ),
          ],
          if (onRecordMore != null) ...[
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: onRecordMore,
              icon: const Icon(Icons.mic, size: 18),
              label: Text(forced ? t('REPETIR CON MI VOZ NATURAL') : t('GRABAR OTRA FRASE')),
            ),
          ],
        ],
      ),
    );
  }
}

/// Medidores del timbre: peso (ligera <-> dramatica) y brillo.
class TimbreMeters extends StatelessWidget {
  const TimbreMeters({super.key, required this.result});
  final VoiceClassification result;

  @override
  Widget build(BuildContext context) {
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('TIMBRE'), style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary)),
          const SizedBox(height: AppSpacing.md),
          _Meter(label: t('Peso vocal'), left: t('Ligera'), right: t('Dramática'), value: result.weightScore),
          const SizedBox(height: AppSpacing.md),
          _Meter(label: t('Brillo'), left: t('Oscuro'), right: t('Brillante'), value: result.brightness),
        ],
      ),
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({required this.label, required this.left, required this.right, required this.value});
  final String label;
  final String left;
  final String right;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textPrimary)),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, c) => TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.5, end: value.clamp(0.0, 1.0)),
            duration: const Duration(milliseconds: 1200),
            curve: AppMotion.expoOut,
            builder: (context, v, _) => SizedBox(
              height: 16,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.centerLeft,
                children: [
                  Container(
                    height: 5,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(3),
                      gradient: const LinearGradient(colors: [AppColors.blue, AppColors.violet, AppColors.sharp]),
                    ),
                  ),
                  Positioned(
                    left: (c.maxWidth - 16) * v,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        boxShadow: [BoxShadow(color: AppColors.aqua.withValues(alpha: 0.7), blurRadius: 10)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(left, style: AppTypography.mono(size: 9)),
            Text(right, style: AppTypography.mono(size: 9)),
          ],
        ),
      ],
    );
  }
}

/// Tabla con rango total, tesitura, registros y passaggio.
class RegisterTable extends StatelessWidget {
  const RegisterTable({super.key, required this.result});
  final VoiceClassification result;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String, Color)>[
      if (result.totalRange != null) (t('Rango total'), _span(result.totalRange!), AppColors.textPrimary),
      if (result.tessitura != null) (t('Tesitura cómoda'), _span(result.tessitura!), AppColors.aqua),
      if (result.chest != null) (t(VoiceRegister.pecho.label), _span(result.chest!), AppColors.flat),
      if (result.mix != null) (t(VoiceRegister.mixta.label), _span(result.mix!), AppColors.violet),
      if (result.head != null) (t(VoiceRegister.cabeza.label), _span(result.head!), AppColors.sharp),
      if (result.passaggio != null) ('Passaggio', midiToNoteName(result.passaggio!), AppColors.textSecondary),
      if (result.speakingF0Hz != null)
        (
          t('Tono al hablar'),
          '${midiToNoteName(const FrequencyToNote().convert(result.speakingF0Hz!).midiNote)} · ${result.speakingF0Hz!.round()} Hz',
          AppColors.textSecondary,
        ),
    ];
    return PremiumCard(
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('TU MAPA VOCAL'), style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary)),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: rows[i].$3),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(rows[i].$1, style: Theme.of(context).textTheme.bodyMedium)),
                  Text(
                    rows[i].$2,
                    style: AppTypography.mono(
                      size: 12,
                      color: AppColors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Subtipos mas afines con barra de afinidad.
class SubtypeRankingCard extends StatelessWidget {
  const SubtypeRankingCard({super.key, required this.result, this.onOpenEncyclopedia});
  final VoiceClassification result;
  final VoidCallback? onOpenEncyclopedia;

  @override
  Widget build(BuildContext context) {
    final top = result.subtypeRanking.isEmpty ? 1.0 : result.subtypeRanking.first.$2;
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t('SUBTIPOS MÁS AFINES'), style: AppTypography.mono(size: 9.5, color: AppColors.textTertiary)),
          const SizedBox(height: AppSpacing.md),
          for (final (name, score) in result.subtypeRanking) ...[
            Row(
              children: [
                Expanded(child: Text(t(name), style: Theme.of(context).textTheme.bodyLarge)),
                Text('${(score / top * 100).round()}%', style: AppTypography.mono(size: 11, color: AppColors.aqua)),
              ],
            ),
            const SizedBox(height: 6),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: (score / top).clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 1100),
              curve: AppMotion.expoOut,
              builder: (context, v, _) => ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(value: v, minHeight: 4, backgroundColor: AppColors.outline),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (result.note != null) ...[
            Text(_tNote(result.note!), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic)),
            const SizedBox(height: AppSpacing.md),
          ],
          if (onOpenEncyclopedia != null)
            GestureDetector(
              onTap: onOpenEncyclopedia,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      t('Ver enciclopedia de voces'),
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall?.copyWith(color: AppColors.aqua, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_forward, size: 14, color: AppColors.aqua),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Zonas de registro para pintar bajo el piano.
List<PianoZone> registerZones(VoiceClassification r) => [
  if (r.chest != null) PianoZone(r.chest!.low, r.chest!.high, AppColors.flat, t('PECHO')),
  if (r.mix != null) PianoZone(r.mix!.low, r.mix!.high, AppColors.violet, t('MIXTA')),
  if (r.head != null) PianoZone(r.head!.low, r.head!.high, AppColors.sharp, t('CABEZA')),
];

/// Datos tecnicos de una medicion, para calibrar la clasificacion con
/// voces reales (el usuario los copia y los manda junto con su voz real).
String measurementReport(VoiceClassification c, {SpeechAnalysisResult? speech, int? low, int? high, String? gender, int? age}) {
  String f(double? v, [int d = 1]) => v == null ? '-' : v.toStringAsFixed(d);
  final tm = speech?.timbre;
  return [
    'StarsVoice · medicion',
    'resultado: ${c.subtype} (${c.family.name}) ${(c.confidence * 100).round()}% forzada=${c.forcedVoice} tentativa=${c.tentative}',
    'ranking: ${c.familyRanking.map((e) => '${e.$1.name}:${(e.$2 * 100).round()}').join(' ')}',
    'declarado: sexo=${gender ?? '-'} edad=${age ?? '-'}',
    if (speech != null) ...[
      'habla: f0=${f(speech.medianFrequencyHz)}Hz p10=${f(speech.lowFrequencyHz)} p90=${f(speech.highFrequencyHz)} voz=${f(speech.voicedSeconds)}s calidad=${f(speech.quality, 2)}',
      'formantes: F1=${f(speech.formant1Hz, 0)} F2=${f(speech.formant2Hz, 0)} F3=${f(speech.formant3Hz, 0)} dF=${f(speech.formantDispersionHz, 0)} tracto=${f(speech.tractLengthCm)}cm n=${speech.formantFrameCount}',
      if (tm != null)
        'timbre: H1H2=${f(tm.bestH1H2Db)} alpha=${f(tm.alphaRatioDb)} anillo=${f(tm.ringDb)} pendiente=${f(tm.slopeDbPerOctave)} centroide=${f(tm.centroidHz, 0)} armonicos=${tm.strongHarmonics}',
      'avisos: ${speech.issues.map((i) => i.name).join(',')}',
    ],
    if (low != null && high != null) 'rango: ${midiToNoteName(low)}-${midiToNoteName(high)}',
    if (c.tessitura != null) 'tesitura: ${midiToNoteName(c.tessitura!.low)}-${midiToNoteName(c.tessitura!.high)} passaggio=${c.passaggio == null ? '-' : midiToNoteName(c.passaggio!)}',
    'peso=${f(c.weightScore, 2)} brillo=${f(c.brightness, 2)}',
  ].join('\n');
}

/// Boton chico "Copiar datos de la medicion".
class CopyMeasurementButton extends StatelessWidget {
  const CopyMeasurementButton({super.key, required this.report});
  final String report;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: report));
        if (!context.mounted) return;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(t('Datos copiados. Si el resultado no es tu voz, mandalos junto con tu voz real.'))),
        );
      },
      icon: const Icon(Icons.upload_file, size: 15, color: AppColors.textTertiary),
      label: Text(
        t('Copiar datos de la medición'),
        style: AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 1),
      ),
    );
  }
}

/// "¿Qué tan seguro es este resultado?": puntaje de confianza con sus
/// motivos y qué hacer para que sea más preciso.
class VoiceReliabilityCard extends StatefulWidget {
  const VoiceReliabilityCard({super.key, required this.result, this.noteAccuracy, this.lowMidi, this.highMidi, this.guest = false});
  final VoiceClassification result;

  /// Voz de otra persona: no se compara con tu historial.
  final bool guest;
  final double? noteAccuracy;
  final int? lowMidi;
  final int? highMidi;

  @override
  State<VoiceReliabilityCard> createState() => _VoiceReliabilityCardState();
}

class _VoiceReliabilityCardState extends State<VoiceReliabilityCard> {
  VoiceReliability? _r;

  @override
  void initState() {
    super.initState();
    VoiceProfileStore.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    VoiceProfileStore.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final h = widget.guest ? const <VoiceTake>[] : await VoiceProfileStore.history();
    final c = widget.guest ? null : await VoiceProfileStore.confirmed();
    if (!mounted) return;
    setState(() => _r = voiceReliability(
          widget.result,
          history: h,
          confirmed: c,
          noteAccuracy: widget.noteAccuracy,
          lowMidi: widget.lowMidi,
          highMidi: widget.highMidi,
        ));
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    if (r == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    final color = [AppColors.warning, AppColors.blue, AppColors.success][r.level];
    return PremiumCard(
      accent: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 58,
                height: 58,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: r.score / 100),
                  duration: const Duration(milliseconds: 1100),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: v,
                          strokeWidth: 5,
                          color: color,
                          backgroundColor: color.withValues(alpha: 0.15),
                        ),
                      ),
                      Text('${(v * 100).round()}%', style: AppTypography.statNumber(size: 15)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t('¿QUÉ TAN SEGURO ES ESTE RESULTADO?'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 1.6)),
                    Text(t(r.label), style: text.titleMedium?.copyWith(color: color)),
                    Text(
                      t('La familia (grave, media, aguda) es lo más confiable; el subtipo es orientativo.'),
                      style: text.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final f in r.factors)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Icon(f.ok ? Icons.check_circle : Icons.help_outline, size: 16, color: f.ok ? AppColors.success : AppColors.warning),
                  const SizedBox(width: 8),
                  Expanded(child: Text(t(f.label), style: text.bodyMedium)),
                ],
              ),
            ),
          if (r.tips.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(t('PARA QUE SEA MÁS PRECISO'), style: AppTypography.mono(size: 9, color: AppColors.textTertiary, letterSpacing: 1.6)),
            const SizedBox(height: 4),
            for (final tip in r.tips.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('→ ${t(tip)}', style: text.bodySmall),
              ),
          ],
        ],
      ),
    );
  }
}
