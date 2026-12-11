import 'package:flutter/material.dart';

import '../app_motion.dart';

/// Entrada cinematografica (fundido + escala + deslizamiento desde abajo)
/// para tarjetas y secciones, como el `rise` del mockup Aurora. Usalo con
/// [delay] escalonado (0, 60ms, 120ms...) para que entren en cascada.
///
/// Rendimiento: el contenido se pinta una vez (RepaintBoundary) y la
/// animacion solo mueve/funde esa capa. Sin blur: con varias tarjetas
/// entrando a la vez, el desenfoque trababa la apertura de las pantallas.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.delay = Duration.zero, this.offset = 24});

  final Widget child;
  final Duration delay;
  final double offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 480));
  late final _curved = CurvedAnimation(parent: _controller, curve: AppMotion.expoOut);

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      // Cascada mas corta: el contenido aparece antes.
      final ms = (widget.delay.inMilliseconds * 0.6).clamp(0, 300).round();
      Future.delayed(Duration(milliseconds: ms), () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curved,
      child: AnimatedBuilder(
        animation: _curved,
        builder: (context, child) {
          // Arbol estable (siempre Transform): cambiarlo al terminar
          // reiniciaria el estado del contenido.
          final t = _curved.value;
          return Transform.translate(
            offset: Offset(0, (1 - t) * widget.offset),
            child: Transform.scale(scale: 0.975 + 0.025 * t, child: child),
          );
        },
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}
