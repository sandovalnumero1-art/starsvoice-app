import 'dart:async';

import 'package:flutter/material.dart';

/// Texto con un barrido de luz que lo recorre cada tanto (no un
/// degradado fijo, que lee como plantilla generica). Usalo con cuidado
/// -- 1 por pantalla como maximo, para un nombre o titulo destacado.
class ShimmerText extends StatefulWidget {
  const ShimmerText(this.text, {super.key, required this.style, this.delay = const Duration(milliseconds: 1400)});

  final String text;
  final TextStyle? style;
  final Duration delay;

  @override
  State<ShimmerText> createState() => _ShimmerTextState();
}

class _ShimmerTextState extends State<ShimmerText> with SingleTickerProviderStateMixin {
  // Barrido de 2.75s y 2.25s de reposo sin pedir cuadros.
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 2750))
    ..addStatusListener(_onStatus);
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    _wait = Timer(widget.delay, () {
      if (mounted) _controller.forward(from: 0);
    });
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _wait = Timer(const Duration(milliseconds: 2250), () {
      if (mounted) _controller.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseColor = widget.style?.color ?? Colors.white;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          // 0 -> 1 -> 0: light band travels left to right then resets, holding briefly at rest.
          final t = _controller.value;
          final sweep = t > 0 && t < 1 ? Curves.easeInOutCubic.transform(t) : 0.0;
          final center = -0.4 + sweep * 1.8;
          return ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) {
              return LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  baseColor,
                  const Color(0xFFCFFAF2),
                  const Color(0xFF6CCBFF),
                  const Color(0xFF9B7BFF),
                  baseColor,
                ],
                stops: [
                  (center - 0.35).clamp(0.0, 1.0),
                  (center - 0.05).clamp(0.0, 1.0),
                  center.clamp(0.0, 1.0),
                  (center + 0.08).clamp(0.0, 1.0),
                  (center + 0.45).clamp(0.0, 1.0),
                ],
              ).createShader(bounds);
            },
            child: child,
          );
        },
        child: Text(widget.text, style: widget.style),
      ),
    );
  }
}
