import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../l10n/l10n.dart';

import 'exercise_list_screen.dart';
import 'home_tab.dart';
import 'profile_screen.dart';
import 'progress_tab.dart';
import 'song_list_screen.dart';
import '../services/app_repositories.dart';
import '../services/auth_service.dart';
import '../services/microphone_access.dart';
import '../services/voice_profile_store.dart';
import '../widgets/app_tour.dart';

/// Shell de navegacion principal: Inicio / Entrenar / Cantar / Progreso /
/// Perfil.
class RootShell extends StatefulWidget {
  const RootShell({super.key, required this.authService, required this.repositories});

  final AuthService authService;
  final AppRepositories repositories;

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> with SingleTickerProviderStateMixin {
  int _index = 0;
  // Las pestañas se construyen recien la primera vez que se abren: el
  // arranque solo arma Inicio en vez de las 5 pantallas a la vez.
  final Set<int> _visited = {0};
  late final _switch = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: 1);
  late final _switchCurve = CurvedAnimation(parent: _switch, curve: AppMotion.expoOut);

  bool _tour = false;

  @override
  void initState() {
    super.initState();
    // El sistema pregunta una sola vez, de entrada, en vez de en medio de un ejercicio.
    WidgetsBinding.instance.addPostFrameCallback((_) => requestMicrophoneUpfront());
    AppTour.isDone().then((done) {
      if (!done && mounted) setState(() => _tour = true);
    });
    AppTour.requested.addListener(_onTourRequested);
    _restoreVoice();
  }

  /// Una vez por instalacion: recupera de la nube las pruebas cantadas si
  /// el historial del telefono las perdio (antes, las habladas las borraban).
  Future<void> _restoreVoice() async {
    try {
      final user = widget.authService.currentUser;
      if (user == null || await VoiceProfileStore.restoreDone()) return;
      final cloud = await widget.repositories.voiceType.fetchRecent(user.id);
      await VoiceProfileStore.restoreSung(cloud);
    } catch (_) {}
  }

  void _onTourRequested() {
    if (AppTour.requested.value && mounted) {
      AppTour.requested.value = false;
      setState(() => _tour = true);
    }
  }

  @override
  void dispose() {
    AppTour.requested.removeListener(_onTourRequested);
    _switchCurve.dispose();
    _switch.dispose();
    super.dispose();
  }

  void _select(int i) {
    if (i == _index) return;
    setState(() {
      _index = i;
      _visited.add(i);
    });
    _switch.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      HomeTab(authService: widget.authService, repositories: widget.repositories),
      ExerciseListScreen(authService: widget.authService, repositories: widget.repositories),
      SongListScreen(authService: widget.authService, repositories: widget.repositories),
      ProgressTab(authService: widget.authService, repositories: widget.repositories),
      ProfileScreen(authService: widget.authService, repositories: widget.repositories),
    ];

    final shell = Scaffold(
      body: FadeTransition(
        opacity: _switchCurve,
        child: AnimatedBuilder(
          animation: _switch,
          builder: (context, child) {
            final t = _switchCurve.value;
            // Solo traslacion: escalar obligaba a re-rasterizar toda la pantalla.
            return Transform.translate(offset: Offset(0, ((1 - t) * 12).roundToDouble()), child: child);
          },
          child: RepaintBoundary(
            child: IndexedStack(
              index: _index,
              children: [
                // Las pestañas ocultas siguen vivas (conservan su estado) pero
                // con sus animaciones en pausa: antes las 5 se animaban a la vez.
                for (var i = 0; i < tabs.length; i++)
                  TickerMode(enabled: i == _index, child: _visited.contains(i) ? tabs[i] : const SizedBox.shrink()),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: GlassNavBar(
        selectedIndex: _index,
        onSelected: _select,
        items: [
          NavBarItem(icon: Icons.home_outlined, selectedIcon: Icons.home, label: t('Inicio'), color: AppColors.violet),
          NavBarItem(
            icon: Icons.fitness_center_outlined,
            selectedIcon: Icons.fitness_center,
            label: t('Entrenar'),
            color: AppColors.aqua,
          ),
          NavBarItem(icon: Icons.mic_none, selectedIcon: Icons.mic, label: t('Cantar'), color: AppColors.pink),
          NavBarItem(
            icon: Icons.insights_outlined,
            selectedIcon: Icons.insights,
            label: t('Progreso'),
            color: AppColors.amber,
          ),
          NavBarItem(icon: Icons.person_outline, selectedIcon: Icons.person, label: t('Perfil'), color: AppColors.blue),
        ],
      ),
    );
    if (!_tour) return shell;
    return Stack(
      children: [
        shell,
        AppTourOverlay(
          onTabChanged: _select,
          onFinished: () {
            AppTour.markDone();
            setState(() => _tour = false);
          },
        ),
      ],
    );
  }
}
