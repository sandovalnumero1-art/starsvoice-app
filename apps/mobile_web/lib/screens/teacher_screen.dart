import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/technique_academy.dart';
import '../services/vocal_teacher.dart';
import '../widgets/tech_glyph.dart';
import 'academy_screen.dart';
import 'ear_training_screen.dart';
import 'routine_screen.dart';

/// Profesor vocal: preguntas en texto, respuestas con la guia de la
/// academia y tus resultados, y botones para practicar.
class TeacherScreen extends StatefulWidget {
  const TeacherScreen({super.key, required this.authService, required this.repositories});
  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<TeacherScreen> createState() => _TeacherScreenState();
}

class _TeacherScreenState extends State<TeacherScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _chat = <(bool, TeacherReply)>[
    (false, TeacherReply('¡Hola! Soy tu profesor vocal. Preguntame cómo hacer una técnica, qué practicar hoy o por qué no te sale una nota.')),
  ];
  bool _thinking = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _ask(String q) async {
    if (q.trim().isEmpty || _thinking) return;
    _input.clear();
    setState(() {
      _chat.add((true, TeacherReply(q.trim())));
      _thinking = true;
    });
    final reply = await VocalTeacher.answer(q);
    if (!mounted) return;
    setState(() {
      _chat.add((false, reply));
      _thinking = false;
    });
    await Future.delayed(const Duration(milliseconds: 60));
    if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: AppMotion.normal, curve: AppMotion.curve);
  }

  void _open(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AuroraScaffold(
      title: t('Profesor vocal'),
      eyebrow: t('Academia vocal'),
      accent: AppColors.violet,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Text(
                t('Responde con la guía de la academia y con tus resultados medidos. Funciona sin conexión. No da diagnósticos médicos.'),
                style: text.bodySmall?.copyWith(color: AppColors.textTertiary),
              ),
            ),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.md),
                children: [
                  for (final (mine, r) in _chat) _Bubble(mine: mine, reply: r, onTech: _openTech, onRoutines: _openRoutines, onEar: () => _open(const EarTrainingScreen())),
                  if (_thinking)
                    const Padding(
                      padding: EdgeInsets.all(AppSpacing.sm),
                      child: Align(alignment: Alignment.centerLeft, child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))),
                    ),
                  if (_chat.length <= 1) ...[
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [for (final s in VocalTeacher.suggestions) ActionChip(label: Text(t(s)), onPressed: () => _ask(t(s)))],
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.sm, AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _ask,
                      decoration: InputDecoration(hintText: t('Escribí tu pregunta…')),
                    ),
                  ),
                  IconButton(onPressed: () => _ask(_input.text), icon: const Icon(Icons.arrow_upward, color: AppColors.violet)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openTech(String id) {
    final tech = TechniqueAcademy.byId(id);
    if (tech != null) _open(TechniqueScreen(tech: tech, authService: widget.authService, repositories: widget.repositories));
  }

  void _openRoutines() => _open(RoutineScreen(authService: widget.authService, repositories: widget.repositories));
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.mine, required this.reply, required this.onTech, required this.onRoutines, required this.onEar});
  final bool mine;
  final TeacherReply reply;
  final ValueChanged<String> onTech;
  final VoidCallback onRoutines;
  final VoidCallback onEar;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        constraints: const BoxConstraints(maxWidth: 520),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: mine ? AppColors.violet.withValues(alpha: 0.22) : AppColors.card,
          borderRadius: BorderRadius.circular(AppRadius.lg).copyWith(
            bottomRight: mine ? const Radius.circular(4) : null,
            bottomLeft: mine ? null : const Radius.circular(4),
          ),
          border: Border.all(color: (mine ? AppColors.violet : AppColors.outline).withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(mine ? reply.text : t(reply.text), style: text.bodyMedium),
            if (reply.techIds.isNotEmpty || reply.openRoutines || reply.openEar) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final id in reply.techIds.take(4))
                    if (TechniqueAcademy.byId(id) case final tech?)
                      ActionChip(
                        avatar: TechGlyph(id, size: 16, color: tech.color),
                        label: Text(t('Practicar {x}', {'x': t(tech.name)})),
                        onPressed: () => onTech(id),
                      ),
                  if (reply.openRoutines) ActionChip(avatar: const Icon(Icons.event, size: 16), label: Text(t('Armar una rutina')), onPressed: onRoutines),
                  if (reply.openEar) ActionChip(avatar: const Icon(Icons.graphic_eq, size: 16), label: Text(t('Entrenamiento auditivo')), onPressed: onEar),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
