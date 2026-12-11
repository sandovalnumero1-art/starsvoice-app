import 'package:flutter/material.dart';

import '../app_motion.dart';

/// Numero que cuenta hacia arriba desde 0 al aparecer, en vez de
/// mostrarse estatico. Si despues cambia [value], cuenta desde el valor
/// que muestra hasta el nuevo (p.ej. los puntos que se van sumando).
class CountUpNumber extends StatefulWidget {
  const CountUpNumber({
    super.key,
    required this.value,
    this.suffix = '',
    required this.style,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 1400),
    this.textAlign,
  });

  final int value;
  final String suffix;
  final TextStyle? style;
  final Duration delay;
  final Duration duration;
  final TextAlign? textAlign;

  @override
  State<CountUpNumber> createState() => _CountUpNumberState();
}

class _CountUpNumberState extends State<CountUpNumber> with SingleTickerProviderStateMixin {
  // El retraso inicial va dentro de la animacion (sin timers sueltos).
  late final _controller = AnimationController(vsync: this, duration: widget.delay + widget.duration);
  late Animation<double> _animation = _build(0, widget.value.toDouble(), widget.delay);

  Animation<double> _build(double from, double to, Duration delay) {
    final total = (delay + widget.duration).inMicroseconds;
    final start = total == 0 ? 0.0 : delay.inMicroseconds / total;
    return Tween<double>(
      begin: from,
      end: to,
    ).animate(CurvedAnimation(parent: _controller, curve: Interval(start, 1, curve: AppMotion.curve)));
  }

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant CountUpNumber oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      final from = _animation.value;
      _controller.duration = widget.duration;
      _animation = _build(from, widget.value.toDouble(), Duration.zero);
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) =>
          Text('${_animation.value.round()}${widget.suffix}', style: widget.style, textAlign: widget.textAlign),
    );
  }
}
