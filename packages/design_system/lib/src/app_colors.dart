import 'package:flutter/material.dart';

/// Paleta "Aurora" de VOICEA: noche azul profunda + trio de marca
/// violeta -> celeste -> verde agua (en vez del violeta->azul generico
/// de "app con IA" que usa todo el mundo). Verde agua = afinado/voz en
/// vivo, celeste = nota baja, violeta claro = nota alta.
class AppColors {
  AppColors._();

  // Noche (fondos), de mas oscuro a mas claro.
  static const bgPrimary = Color(0xFF0A0A20);
  static const bgSecondary = Color(0xFF131235);
  static const card = Color(0xFF191B4A);
  static const cardElevated = Color(0xFF22245E);
  static const outline = Color(0xFF3A3A80);

  static const violet = Color(0xFFA98BFF);
  static const violetDeep = Color(0xFF5A32E0);
  static const blue = Color(0xFF5CD2FF); // celeste
  static const aqua = Color(0xFF4FF2D2); // verde agua

  /// Acentos calidos: dan color propio a secciones (Cantar, Progreso...).
  static const pink = Color(0xFFFF6BC9);
  static const amber = Color(0xFFFFB347);

  /// Alias historico (varios widgets ya usaban blueViolet/gradientButtonStart).
  static const blueViolet = Color(0xFF7A6CF0);
  static const gradientButtonStart = violet;
  static const gradientButtonEnd = aqua;

  /// Degradado de marca: violeta -> celeste -> verde agua, en ese orden.
  static const gradientPrimary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [violet, blue, aqua],
    stops: [0, 0.55, 1],
  );

  /// Degradado calido: violeta -> rosa -> ambar.
  static const gradientWarm = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [violet, pink, amber],
    stops: [0, 0.55, 1],
  );

  static const gradientSurface = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [violet, blue],
  );

  static const textPrimary = Color(0xFFF2F5FF);
  static const textSecondary = Color(0xFFB4BEDC);
  static const textTertiary = Color(0xFF97A1C2);

  /// Afinado / voz en vivo.
  static const success = aqua;

  /// Nota demasiado alta (violeta claro: distinto de "nota baja" a proposito
  /// para no depender solo del color).
  static const sharp = Color(0xFFC69BFF);

  /// Nota demasiado baja.
  static const flat = Color(0xFF7FC8FF);

  static const warning = Color(0xFFFFC857);
  static const error = Color(0xFFFF5E6C);
}
