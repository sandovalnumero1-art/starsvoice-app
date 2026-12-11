import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Loop decorativo de baja frecuencia: un valor 0..1 que avanza con el
/// tiempo real y avisa [fps] veces por segundo, SIN un Ticker a 60 fps.
///
/// Para adornos lentos (luces de fondo, particulas, pentagrama, rayos)
/// 12-30 fps se ven igual de fluidos, y como no piden cuadros a 60 fps la
/// pantalla puede quedarse quieta entre repintados: mucho menos trabajo de
/// CPU/GPU y bateria. Usalo con [DecorLoopHost], que lo pausa cuando el
/// widget no esta visible (pestañas ocultas, pantallas tapadas).
class DecorLoop extends ChangeNotifier {
  DecorLoop({required this.period, this.fps = 30, this.phase = 0});

  final Duration period;
  final int fps;

  /// Desfase inicial (0..1).
  final double phase;

  final Stopwatch _clock = Stopwatch();
  Timer? _timer;

  double get value => (_clock.elapsedMicroseconds / period.inMicroseconds + phase) % 1.0;

  bool get isRunning => _timer != null;

  void start() {
    if (_timer != null) return;
    _clock.start();
    _timer = Timer.periodic(Duration(microseconds: 1000000 ~/ fps), (_) => notifyListeners());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}

/// Crea [DecorLoop]s atados al ciclo de vida del widget: arrancan solo si
/// el widget esta visible (respeta [TickerMode]) y se liberan solos.
mixin DecorLoopHost<T extends StatefulWidget> on State<T> {
  final List<DecorLoop> _loops = [];
  ValueListenable<bool>? _tickerMode;

  DecorLoop decorLoop(Duration period, {int fps = 30, double phase = 0}) {
    final loop = DecorLoop(period: period, fps: fps, phase: phase);
    _loops.add(loop);
    if (_tickerMode?.value ?? false) loop.start();
    return loop;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final notifier = TickerMode.getNotifier(context);
    if (!identical(notifier, _tickerMode)) {
      _tickerMode?.removeListener(_syncLoops);
      _tickerMode = notifier..addListener(_syncLoops);
    }
    _syncLoops();
  }

  void _syncLoops() {
    final enabled = _tickerMode?.value ?? true;
    for (final loop in _loops) {
      enabled ? loop.start() : loop.stop();
    }
  }

  @override
  void dispose() {
    _tickerMode?.removeListener(_syncLoops);
    for (final loop in _loops) {
      loop.dispose();
    }
    super.dispose();
  }
}
