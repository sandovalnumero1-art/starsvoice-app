import 'package:core_models/core_models.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/pro_status.dart';
import '../services/students_store.dart';
import 'pro_screen.dart';
import 'student_detail_screen.dart';

/// Carpeta "Mis cantantes" (solo Pro): alumnos o amigos con su tipo de voz,
/// su rango y el historial de pruebas para ver si mejoran.
class StudentsScreen extends StatefulWidget {
  const StudentsScreen({super.key, required this.authService, required this.repositories});

  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  late Future<List<Student>> _future;

  @override
  void initState() {
    super.initState();
    StudentsStore.userId = widget.authService.currentUser?.id;
    _future = StudentsStore.load();
  }

  void _reload() => setState(() => _future = StudentsStore.load());

  Future<void> _add() async {
    final created = await showDialog<Student>(context: context, builder: (_) => const _NewStudentDialog());
    if (created == null || !mounted) return;
    _reload();
    await _open(created);
  }

  Future<void> _open(Student s) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StudentDetailScreen(
          student: s,
          authService: widget.authService,
          repositories: widget.repositories,
        ),
      ),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ProStatus.active,
      builder: (context, pro, _) => AuroraScaffold(
        title: t('Mis cantantes'),
        eyebrow: 'PRO',
        accent: AppColors.amber,
        trailing: pro
            ? IconButton(onPressed: _add, icon: const Icon(Icons.person_add_alt_1), tooltip: t('Agregar cantante'))
            : null,
        body: pro ? _list() : _locked(context),
      ),
    );
  }

  Widget _locked(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
      children: [
        const FadeSlideIn(
          child: Center(
            child: AuroraIconCore(
              size: 70,
              outerSize: 150,
              child: Icon(Icons.folder_shared, size: 30, color: Colors.white),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FadeSlideIn(
          delay: const Duration(milliseconds: 60),
          child: PremiumCard(
            elevated: true,
            accent: AppColors.amber,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t('Tu carpeta de alumnos y amigos'), style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  t(
                    'Si das clases de canto, guardá la voz de cada alumno: tipo de voz, rango vocal, afinación y estabilidad en cada prueba. Volvé a medirlos cuando quieras y vas a ver cuánto mejoraron. También sirve para comparar con tus amigos.',
                  ),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(t('Disponible en StarsVoice Pro.'), style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        FadeSlideIn(
          delay: const Duration(milliseconds: 120),
          child: GradientButton(
            label: t('HACERME PRO'),
            icon: Icons.star,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ProScreen(authService: widget.authService, repositories: widget.repositories),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _list() {
    return FutureBuilder<List<Student>>(
      future: _future,
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final students = snap.data!;
        if (students.isEmpty) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
            children: [
              const FadeSlideIn(
                child: Center(
                  child: AuroraIconCore(
                    size: 70,
                    outerSize: 150,
                    child: Icon(Icons.folder_shared, size: 30, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FadeSlideIn(
                delay: const Duration(milliseconds: 60),
                child: Text(
                  t('Todavía no guardaste a nadie. Agregá un alumno o amigo y hacele la prueba de rango desde su ficha.'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              FadeSlideIn(
                delay: const Duration(milliseconds: 120),
                child: GradientButton(label: t('AGREGAR CANTANTE'), icon: Icons.person_add_alt_1, onPressed: _add),
              ),
            ],
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
          itemCount: students.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, i) {
            if (i == students.length) {
              return Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: OutlinedButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.person_add_alt_1, size: 18),
                  label: Text(t('AGREGAR CANTANTE')),
                ),
              );
            }
            final s = students[i];
            return FadeSlideIn(
              delay: Duration(milliseconds: 40 * i),
              child: PremiumCard(
                accent: AppColors.amber,
                padding: EdgeInsets.zero,
                onTap: () => _open(s),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.cardElevated,
                    child: Text(s.name.isEmpty ? '?' : s.name[0].toUpperCase()),
                  ),
                  title: Text(s.name),
                  subtitle: Text(_summary(s)),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _summary(Student s) {
    final r = s.latest;
    if (r == null) return t('Sin pruebas todavía');
    final range = '${midiToNoteName(r.lowMidi)}–${midiToNoteName(r.highMidi)}';
    return '${t(r.subtype)} · $range · ${t('{n} pruebas', {'n': s.records.length})}';
  }
}

class _NewStudentDialog extends StatefulWidget {
  const _NewStudentDialog();

  @override
  State<_NewStudentDialog> createState() => _NewStudentDialogState();
}

class _NewStudentDialogState extends State<_NewStudentDialog> {
  final _name = TextEditingController();
  String? _gender;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _saving) return;
    setState(() => _saving = true);
    final s = await StudentsStore.add(name: _name.text, gender: _gender);
    if (mounted) Navigator.of(context).pop(s);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(t('Nuevo cantante')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: t('Nombre')),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(t('Sexo (ayuda a clasificar su voz)'), style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              for (final (value, label) in [('female', 'Mujer'), ('male', 'Hombre')])
                ChoiceChip(
                  label: Text(t(label)),
                  selected: _gender == value,
                  onSelected: (sel) => setState(() => _gender = sel ? value : null),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t('Cancelar'))),
        FilledButton(onPressed: _name.text.trim().isEmpty ? null : _save, child: Text(t('Guardar'))),
      ],
    );
  }
}
