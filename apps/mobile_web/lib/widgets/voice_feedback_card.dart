import 'package:audio_engine/audio_engine.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/students_store.dart';
import '../services/voice_profile_store.dart';

/// "¿Acertó?": el usuario (o su profesor) indica su tipo de voz real y se
/// guarda junto con todas las mediciones (users/{uid}/voice_feedback). Con
/// esos casos reales se calibra la clasificacion.
class VoiceFeedbackCard extends StatefulWidget {
  const VoiceFeedbackCard({super.key, required this.result, required this.report, this.student});

  final VoiceClassification result;

  /// Datos tecnicos de la medicion ([measurementReport]).
  final String report;

  /// Nombre del alumno si la prueba fue para su carpeta.
  final String? student;

  @override
  State<VoiceFeedbackCard> createState() => _VoiceFeedbackCardState();
}

enum _Stage { ask, pick, thanks }

const _contratenor = 'contratenor';

class _VoiceFeedbackCardState extends State<VoiceFeedbackCard> {
  _Stage _stage = _Stage.ask;

  Future<void> _send(String actual) async {
    setState(() => _stage = _Stage.thanks);
    if (widget.student == null) {
      final family = actual == _contratenor ? VoiceType.tenor : VoiceType.values.byName(actual);
      await VoiceProfileStore.confirm(family);
    }
    final c = widget.result;
    final uid = StudentsStore.userId;
    if (uid == null) return;
    final correct = actual == c.family.name || (actual == _contratenor && c.subtype.startsWith('Contratenor'));
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).collection('voice_feedback').add({
        'actual': actual,
        'correct': correct,
        'predictedFamily': c.family.name,
        'predictedSubtype': c.subtype,
        'confidence': c.confidence,
        'fromSinging': c.fromSinging,
        'ranking': {for (final (f, p) in c.familyRanking) f.name: p},
        'student': widget.student,
        'report': widget.report,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PremiumCard(
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        child: switch (_stage) {
          _Stage.thanks => Row(
            children: [
              const Icon(Icons.star, size: 18, color: AppColors.pink),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(t('¡Gracias! Con tu respuesta la app aprende a reconocer mejor cada voz.'), style: text.bodyMedium)),
            ],
          ),
          _Stage.ask => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('¿ACERTÓ?'), style: AppTypography.mono(size: 9.5, color: AppColors.aqua)),
              const SizedBox(height: AppSpacing.sm),
              Text(
                t('Si sabés tu tipo de voz real (por ejemplo, te lo dijo un profesor de canto), contáselo a la app: así aprende con voces reales.'),
                style: text.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _send(widget.result.subtype.startsWith('Contratenor') ? _contratenor : widget.result.family.name),
                    icon: const Icon(Icons.check, size: 18),
                    label: Text(t('Sí, acertó')),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _stage = _Stage.pick),
                    icon: const Icon(Icons.tune, size: 18),
                    label: Text(t('No, soy otro')),
                  ),
                ],
              ),
            ],
          ),
          _Stage.pick => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('¿CUÁL ES TU TIPO DE VOZ REAL?'), style: AppTypography.mono(size: 9.5, color: AppColors.aqua)),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final v in VoiceType.values)
                    ActionChip(label: Text(voiceTypeLabels[v]!), onPressed: () => _send(v.name)),
                  ActionChip(label: Text(t('Contratenor')), onPressed: () => _send(_contratenor)),
                ],
              ),
              TextButton(onPressed: () => setState(() => _stage = _Stage.ask), child: Text(t('Volver'))),
            ],
          ),
        },
      ),
    );
  }
}
