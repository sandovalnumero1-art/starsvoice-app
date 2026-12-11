import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Tipografia "Aurora": Instrument Serif para titulos/numeros destacados
/// (con acentos en italica), Inter para el resto de la interfaz. La
/// combinacion serif+sans le da mas caracter que una sola familia
/// sans-serif "de plantilla" en toda la app.
class AppTypography {
  AppTypography._();

  static TextStyle _sans(double size, FontWeight weight, Color color, {double? height, double? letterSpacing}) {
    return GoogleFonts.getFont(
      'Inter',
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle _serif(double size, Color color, {double? height, double? letterSpacing, bool italic = false}) {
    return GoogleFonts.getFont(
      'Instrument Serif',
      fontSize: size,
      fontWeight: FontWeight.w400,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static TextTheme buildTextTheme() {
    const semiBold = FontWeight.w600;
    const medium = FontWeight.w500;
    const regular = FontWeight.w400;

    return TextTheme(
      // Resultados destacados: rango vocal, porcentajes, XP -- serif grande.
      displayLarge: _serif(44, AppColors.textPrimary, height: 1.0, letterSpacing: -0.5),
      displayMedium: _serif(36, AppColors.textPrimary, height: 1.02, letterSpacing: -0.5),
      displaySmall: _serif(30, AppColors.textPrimary, height: 1.05),

      // Titulos principales de pantalla -- serif.
      headlineLarge: _serif(34, AppColors.textPrimary, height: 1.05, letterSpacing: -0.3),
      headlineMedium: _serif(28, AppColors.textPrimary, height: 1.08),
      headlineSmall: _serif(24, AppColors.textPrimary, height: 1.1),

      // Subtitulos, nombres de tarjetas, opciones de menu -- sans.
      titleLarge: _sans(20, semiBold, AppColors.textPrimary, height: 1.3),
      titleMedium: _sans(17, semiBold, AppColors.textPrimary, height: 1.3),
      titleSmall: _sans(15, semiBold, AppColors.textSecondary, height: 1.3),

      // Texto explicativo -- sans.
      bodyLarge: _sans(17, regular, AppColors.textPrimary, height: 1.4),
      bodyMedium: _sans(15, regular, AppColors.textSecondary, height: 1.45),
      bodySmall: _sans(13, medium, AppColors.textSecondary, height: 1.4),

      // Botones y etiquetas -- sans.
      labelLarge: _sans(16, semiBold, AppColors.textPrimary, height: 1.2),
      labelMedium: _sans(13, medium, AppColors.textSecondary, height: 1.2),
      labelSmall: _sans(11, medium, AppColors.textTertiary, height: 1.2, letterSpacing: 0.4),
    );
  }

  /// Para numeros muy grandes que no encajan en la escala de Material
  /// (p.ej. el resultado de la prueba de rango, "G2 — E4").
  static TextStyle statNumber({double size = 44, Color color = AppColors.textPrimary}) {
    return _serif(size, color, height: 1.0, letterSpacing: -1);
  }

  /// Texto en italica serif, para acentos con voz propia (p.ej. "la luz
  /// de una voz que afina"). Usalo con moderacion -- un acento por
  /// pantalla como mucho.
  static TextStyle serifItalic({double size = 20, Color color = AppColors.textPrimary}) {
    return _serif(size, color, italic: true);
  }

  /// Etiquetas mono-espaciadas (datos, notas, contadores). Sin una
  /// familia monoespaciada real cargada; Inter con tracking amplio da
  /// un efecto similar para textos cortos en mayusculas.
  static TextStyle mono({double size = 11, Color color = AppColors.textTertiary, double letterSpacing = 1.6}) {
    return _sans(size, FontWeight.w500, color, letterSpacing: letterSpacing);
  }

  /// Nombre/logo de la app.
  static TextStyle get wordmark => _serif(28, AppColors.textPrimary, letterSpacing: 2);
}
