import 'package:flutter/material.dart';

/// Titulo de pantalla pintado con el color de la seccion (de claro a intenso).
class GradientTitle extends StatelessWidget {
  const GradientTitle(this.text, {super.key, required this.accent, this.style, this.maxLines = 1});

  final String text;
  final Color accent;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => LinearGradient(
        colors: [Color.lerp(accent, Colors.white, 0.75)!, Color.lerp(accent, Colors.white, 0.25)!, accent],
        stops: const [0, 0.45, 1],
      ).createShader(bounds),
      child: Text(text, maxLines: maxLines, overflow: TextOverflow.ellipsis, style: style),
    );
  }
}
