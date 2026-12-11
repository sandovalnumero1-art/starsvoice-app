import 'package:shared_preferences/shared_preferences.dart';

/// Flag local (por dispositivo) de si el usuario ya vio el onboarding.
/// No se sincroniza entre dispositivos a proposito: es solo UX, no dato
/// de negocio.
class OnboardingService {
  static const _key = 'onboarding_completed';

  Future<bool> isCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key) ?? false;
  }

  Future<void> markCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
  }
}
