import 'package:flutter/animation.dart';

/// Duraciones y curvas compartidas para que las animaciones se sientan
/// consistentes ("musicales", no bruscas) en toda la app.
class AppMotion {
  AppMotion._();

  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 300);
  static const slow = Duration(milliseconds: 500);

  static const curve = Curves.easeOutCubic;
  static const bouncy = Curves.easeOutBack;

  /// Curva "resorte" (cubic-bezier(.34,1.56,.64,1)) para apariciones con
  /// rebote: logros, pills de navegacion activos, iconos que aparecen.
  static const spring = Cubic(0.34, 1.56, 0.64, 1);

  /// Expo-out del mockup Aurora (cubic-bezier(.22,1,.36,1)): entradas.
  static const expoOut = Cubic(0.22, 1, 0.36, 1);

  /// "Ataque de nota": golpe rapido y caida larga, para pulsos a tempo.
  static const attack = Cubic(0.05, 0.9, 0.3, 1);

  /// In-out para loops (cubic-bezier(.65,0,.35,1)).
  static const glide = Cubic(0.65, 0, 0.35, 1);

  /// Una negra a 96 BPM: todo lo que late, late a este tempo.
  static const beat = Duration(milliseconds: 625);

  /// Duracion de una entrada de tarjeta/titulo con blur+slide.
  static const entrance = Duration(milliseconds: 950);

  /// Periodo de "respiracion" de los orbes de luz ambiente.
  static const ambient = Duration(seconds: 18);
}
