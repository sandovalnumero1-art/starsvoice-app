import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:core_models/core_models.dart' show Entitlement;
import 'package:flutter_localizations/flutter_localizations.dart';

import 'l10n/l10n.dart';

import 'screens/login_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/singer_info_screen.dart';
import 'services/singer_info_store.dart';
import 'screens/root_shell.dart';
import 'screens/splash_screen.dart';
import 'services/ad_service.dart';
import 'services/app_repositories.dart';
import 'services/auth_service.dart';
import 'services/demo/demo_auth_service.dart';
import 'services/onboarding_service.dart';
import 'services/pro_status.dart';

/// true cuando Firebase arranco bien (cuentas y datos en la nube).
bool firebaseReady = false;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    // La configuracion sale de android/app/google-services.json.
    await Firebase.initializeApp();
    firebaseReady = true;
    // Errores de los usuarios -> Firebase Crashlytics (solo en release).
    await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(!kDebugMode);
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (_) {
    firebaseReady = false;
  }
  await initLanguage();
  // Sin frenar el arranque: el formulario de consentimiento (si toca) sale encima.
  unawaited(AdService.initialize());
  // StarsVoice Pro: lo guardado + lo que diga Google Play (sin frenar el arranque).
  unawaited(ProStatus.init());
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLanguage,
      builder: (context, lang, _) => MaterialApp(
      key: ValueKey(lang),
      title: 'StarsVoice',
      locale: Locale(lang),
      supportedLocales: [for (final code in appLanguages.keys) Locale(code)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      home: SplashGate(child: firebaseReady ? const AuthGate() : const _FirebaseNotReadyScreen()),
      ),
    );
  }
}

/// Muestra [SplashScreen] un instante al arrancar y despues cruza en fade
/// hacia la pantalla real (login/auth gate).
class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.child});

  final Widget child;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    Future.delayed(splashDuration, _skip);
  }

  void _skip() {
    if (mounted && _showSplash) setState(() => _showSplash = false);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      child: _showSplash
          // Tocar la pantalla saltea el splash.
          ? GestureDetector(key: const ValueKey('splash'), onTap: _skip, child: const SplashScreen())
          : KeyedSubtree(key: const ValueKey('app'), child: widget.child),
    );
  }
}

/// Decide entre LoginScreen y HomeScreen segun el estado de sesion de
/// Supabase, y se actualiza solo con cada cambio (login/logout/refresh).
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final AuthService _authService = FirebaseAuthService();
  late final AppRepositories _repositories = AppRepositories.firebase();
  final _onboardingService = OnboardingService();
  late final Stream<AppUser?> _userStream = _authService.userChanges.asBroadcastStream();
  StreamSubscription<AppUser?>? _userSub;

  @override
  void initState() {
    super.initState();
    _userSub = _userStream.listen(_syncEntitlement);
    _syncEntitlement(_authService.currentUser);
  }

  @override
  void dispose() {
    _userSub?.cancel();
    super.dispose();
  }

  /// Plan que StarsVoice le otorgo a la cuenta (ademas de la suscripcion de Play).
  Future<void> _syncEntitlement(AppUser? user) async {
    if (user == null) {
      ProStatus.clearGrant();
      return;
    }
    try {
      final Entitlement entitlement = await _repositories.profile.fetchEntitlement(user.id);
      ProStatus.applyEntitlement(entitlement);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      stream: _userStream,
      initialData: _authService.currentUser,
      builder: (context, snapshot) {
        final isLoggedIn = snapshot.data != null;
        // Firebase restaura la sesion guardada un instante despues de
        // arrancar: hasta que avise, no mostrar el login (parecia que
        // la app pedia ingresar de nuevo cada vez).
        if (!isLoggedIn && snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (!isLoggedIn) {
          return LoginScreen(authService: _authService, repositories: _repositories);
        }

        final userId = snapshot.data!.id;
        return FutureBuilder<List<bool>>(
          key: ValueKey(userId),
          future: Future.wait([_onboardingService.isCompleted(), SingerInfoStore.load().then((i) => i != null)]),
          builder: (context, onboardingSnapshot) {
            if (!onboardingSnapshot.hasData) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            if (!onboardingSnapshot.data![1]) {
              return SingerInfoScreen(
                onFinished: (info) async {
                  try {
                    await _repositories.profile.saveSingerInfo(
                      userId,
                      gender: info.gender,
                      age: info.age,
                      experience: info.experience,
                    );
                  } catch (_) {}
                  await SingerInfoStore.save(gender: info.gender, age: info.age, experience: info.experience);
                  setState(() {});
                },
              );
            }
            if (!onboardingSnapshot.data![0]) {
              return OnboardingScreen(
                onFinished: () async {
                  await _onboardingService.markCompleted();
                  setState(() {});
                },
              );
            }
            return RootShell(authService: _authService, repositories: _repositories);
          },
        );
      },
    );
  }
}

/// Sin Firebase no hay cuentas posibles, pero se puede igual explorar toda
/// la app con datos de ejemplo en memoria.
class _FirebaseNotReadyScreen extends StatelessWidget {
  const _FirebaseNotReadyScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t('No se pudo conectar con StarsVoice (Firebase).\nRevisá tu conexión o que el archivo google-services.json esté en android/app.'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => RootShell(authService: DemoAuthService(), repositories: AppRepositories.demo()),
                    ),
                  );
                },
                child: Text(t('Probar la app en modo demo')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
