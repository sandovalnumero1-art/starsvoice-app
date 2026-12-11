import 'package:flutter/material.dart';

/// Sombras muy suaves para dar profundidad sutil sin recurrir a bordes.
class AppShadows {
  AppShadows._();

  static const card = [BoxShadow(color: Color(0x40000000), blurRadius: 24, offset: Offset(0, 8))];

  static const cardElevated = [BoxShadow(color: Color(0x59000000), blurRadius: 32, offset: Offset(0, 12))];

  static List<BoxShadow> glow(Color color) => [
    BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 24, spreadRadius: -4),
  ];
}
