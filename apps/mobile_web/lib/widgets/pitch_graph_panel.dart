import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../l10n/l10n.dart';

const _solfege = ['Do', 'Do#', 'Re', 'Re#', 'Mi', 'Fa', 'Fa#', 'Sol', 'Sol#', 'La', 'La#', 'Si'];
const _naturals = {0, 2, 4, 5, 7, 9, 11};

/// Celeste del rayo guia.
const _beamColor = Color(0xFF5CE1FF);
const _far = Color(0xFFFF6FA8);

/// "Re3": nombre de la nota con su octava (Do4 = el Do central).
String noteWithOctave(int midi) => '${_solfege[midi % 12]}${midi ~/ 12 - 1}';

Color _accuracyColor(double centsOff) {
  if (centsOff <= 35) return AppColors.aqua;
  if (centsOff <= 65) return AppColors.warning;
  return _far;
}

/// Panel de karaoke en tiempo real: la melodia avanza como un rayo celeste
/// que pasa por la linea de "ahora", tu voz se dibuja encima en el mismo
/// instante (del color de la precision) y abajo la letra se va llenando.
class PitchGraphPanel extends StatelessWidget {
  const PitchGraphPanel({
    super.key,
    required this.midiNotes,
    required this.lyrics,
    required this.noteStarts,
    required this.noteDurations,
    required this.judgements,
    required this.currentIndex,
    required this.clock,
    required this.liveMidi,
    required this.level,
    required this.singing,
    this.grades,
    this.notePoints,
    this.phraseBonus,
    this.combo,
    this.multiplier = 1,
  });

  final List<int> midiNotes;
  final List<String> lyrics;

  /// Calificacion, puntos y bonus de frase de cada nota (paralelas a las
  /// notas): con esto salen los carteles "¡PERFECTO! +240" y la racha.
  final List<NoteGrade?>? grades;
  final List<int>? notePoints;
  final List<int>? phraseBonus;
  final int? combo;
  final int multiplier;

  /// Comienzo y duracion de cada nota, en segundos de cancion.
  final List<double> noteStarts;
  final List<double> noteDurations;
  final List<NoteJudgement?> judgements;
  final int currentIndex;

  /// Segundos de cancion ahora (negativo durante la entrada).
  final double Function() clock;
  final ValueListenable<double?> liveMidi;
  final ValueListenable<double> level;
  final bool singing;

  int get _combo {
    var streak = 0;
    for (var i = judgements.length - 1; i >= 0; i--) {
      final judgement = judgements[i];
      if (judgement == null) continue;
      if (judgement != NoteJudgement.correct) break;
      streak++;
    }
    return streak;
  }

  @override
  Widget build(BuildContext context) {
    final combo = this.combo ?? _combo;
    final hits = judgements.where((j) => j == NoteJudgement.correct).length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: DecoratedBox(
        // Marco con el degradado de la app y un resplandor suave afuera.
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(29.5),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.violet.withValues(alpha: 0.75),
              AppColors.blue.withValues(alpha: 0.35),
              AppColors.aqua.withValues(alpha: 0.7),
            ],
          ),
          boxShadow: [BoxShadow(color: AppColors.violet.withValues(alpha: 0.28), blurRadius: 30, spreadRadius: -4)],
        ),
        child: Padding(
          padding: const EdgeInsets.all(1.4),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: RepaintBoundary(
              // Fondo oscuro translucido (sin difuminar la camara en cada cuadro:
              // asi el panel va fluido).
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFF0B0F22).withValues(alpha: 0.78),
                      const Color(0xFF05070F).withValues(alpha: 0.9),
                    ],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 2),
                      child: Row(
                        children: [
                          _MicMeter(level: level, liveMidi: liveMidi),
                          const SizedBox(width: 10),
                          _LiveNoteReadout(liveMidi: liveMidi),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _SongProgress(clock: clock, noteStarts: noteStarts, noteDurations: noteDurations),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '$hits/${midiNotes.length}',
                            style: AppTypography.mono(size: 10, color: AppColors.textSecondary, letterSpacing: 1),
                          ),
                          const SizedBox(width: 6),
                          ComboBadge(combo: combo, multiplier: multiplier, label: t('RACHA')),
                        ],
                      ),
                    ),
                    _PitchGraph(
                      midiNotes: midiNotes,
                      noteStarts: noteStarts,
                      noteDurations: noteDurations,
                      judgements: judgements,
                      clock: clock,
                      liveMidi: liveMidi,
                      level: level,
                      singing: singing,
                      grades: grades,
                      notePoints: notePoints,
                      phraseBonus: phraseBonus,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: KaraokeLyrics(
                        lyrics: lyrics,
                        currentIndex: currentIndex,
                        judgements: judgements,
                        singing: singing,
                        durations: noteDurations,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lectura en vivo de lo que cantas: nota con octava y frecuencia.
class _LiveNoteReadout extends StatelessWidget {
  const _LiveNoteReadout({required this.liveMidi});
  final ValueListenable<double?> liveMidi;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 104,
      child: ValueListenableBuilder<double?>(
        valueListenable: liveMidi,
        builder: (context, live, _) {
          if (live == null) {
            return Text(
              t('TU NOTA  —'),
              style: AppTypography.mono(size: 10, color: AppColors.textTertiary, letterSpacing: 1.6),
            );
          }
          final hz = 440 * math.pow(2, (live - 69) / 12);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                noteWithOctave(live.round()),
                style: AppTypography.statNumber(
                  size: 18,
                  color: Colors.white,
                ).copyWith(shadows: const [Shadow(color: AppColors.aqua, blurRadius: 10)]),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  '${hz.round()} Hz',
                  overflow: TextOverflow.clip,
                  style: AppTypography.mono(size: 9, color: AppColors.textSecondary, letterSpacing: 0.4),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// "Te estoy escuchando": 5 barritas con el volumen del microfono que se
/// ponen aqua cuando se reconoce una nota en tu voz.
class _MicMeter extends StatelessWidget {
  const _MicMeter({required this.level, required this.liveMidi});
  final ValueListenable<double> level;
  final ValueListenable<double?> liveMidi;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([level, liveMidi]),
      builder: (context, _) {
        final v = level.value;
        final hearingNote = liveMidi.value != null;
        final color = hearingNote ? AppColors.aqua : (v > 0.08 ? AppColors.warning : AppColors.textTertiary);
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 5; i++)
              Container(
                width: 3,
                height: 4 + i * 2.5,
                margin: const EdgeInsets.only(right: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(1.5),
                  color: v >= (i + 1) / 6 ? color : Colors.white.withValues(alpha: 0.12),
                  boxShadow: v >= (i + 1) / 6 && hearingNote
                      ? [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 4)]
                      : null,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Linea fina con el avance de la cancion.
class _SongProgress extends StatefulWidget {
  const _SongProgress({required this.clock, required this.noteStarts, required this.noteDurations});
  final double Function() clock;
  final List<double> noteStarts;
  final List<double> noteDurations;

  @override
  State<_SongProgress> createState() => _SongProgressState();
}

class _SongProgressState extends State<_SongProgress> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => _value.value = _progress())..start();
  final _value = ValueNotifier<double>(0);

  double _progress() {
    if (widget.noteStarts.isEmpty) return 0;
    final total = widget.noteStarts.last + widget.noteDurations.last;
    return (widget.clock() / total).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _ticker;
    return ValueListenableBuilder<double>(
      valueListenable: _value,
      builder: (context, v, _) => Container(
        height: 3,
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(2)),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: v,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: const LinearGradient(colors: [AppColors.violet, _beamColor]),
              boxShadow: [BoxShadow(color: _beamColor.withValues(alpha: 0.6), blurRadius: 6)],
            ),
          ),
        ),
      ),
    );
  }
}

class _VoicePoint {
  _VoicePoint(this.time, this.midi, this.alpha, [this.level = 0.5]);
  final double level;
  final double time;
  final double midi;
  final double alpha;
}

class _Spark {
  _Spark(this.angle, this.speed, this.size);
  final double angle;
  final double speed;
  final double size;
}

/// Chispita que sale de tu voz mientras estas afinado.
class _Mote {
  _Mote(this.born, this.midi, this.vx, this.vy, this.color);
  final double born;
  final double midi;
  final double vx;
  final double vy;
  final Color color;
}

class _Hit {
  _Hit(this.index, this.color, this.t, this.sparks, this.label, {this.points, this.pop = 0, this.stars = false});
  final int index;
  final Color color;
  final double t;
  final List<_Spark> sparks;

  /// Cartel que sube desde la nota: ¡PERFECTO! / ¡GENIAL! / BIEN / ALTO...
  final TextPainter label;

  /// "+240" debajo del cartel.
  final TextPainter? points;

  /// Cuanto "salta" el cartel al aparecer (0 = nada).
  final double pop;

  /// Las chispas son estrellas (nota perfecta).
  final bool stars;

  void dispose() {
    label.dispose();
    points?.dispose();
  }
}

/// Cartel grande en el centro del grafico: "¡FRASE PERFECTA! +300".
class _Banner {
  _Banner(this.t, this.text);
  final double t;
  final TextPainter text;
}

class _PitchGraph extends StatefulWidget {
  const _PitchGraph({
    required this.midiNotes,
    required this.noteStarts,
    required this.noteDurations,
    required this.judgements,
    required this.clock,
    required this.liveMidi,
    required this.level,
    required this.singing,
    this.grades,
    this.notePoints,
    this.phraseBonus,
  });

  final List<int> midiNotes;
  final List<double> noteStarts;
  final List<double> noteDurations;
  final List<NoteJudgement?> judgements;
  final double Function() clock;
  final ValueListenable<double?> liveMidi;
  final ValueListenable<double> level;
  final bool singing;
  final List<NoteGrade?>? grades;
  final List<int>? notePoints;
  final List<int>? phraseBonus;

  @override
  State<_PitchGraph> createState() => _PitchGraphState();
}

class _PitchGraphState extends State<_PitchGraph> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _repaint = ValueNotifier<int>(0);
  final _random = math.Random(11);

  double _t = 0;
  double _wall = 0;
  double? _voice;

  /// Centro vertical del grafico (MIDI): sigue a la melodia para que cada
  /// semitono se vea grande.
  double? _center;
  double _voiceAlpha = 0;
  double _level = 0;
  final _trail = <_VoicePoint>[];
  final _hits = <_Hit>[];
  final _motes = <_Mote>[];
  final _banners = <_Banner>[];
  final _bannered = <int>{};

  /// Momento (reloj de pared) en que se juzgo cada nota: la capsula
  /// destella al calificarse.
  final _judgedAt = <int, double>{};
  late List<NoteJudgement?> _seen;
  final Map<(int, Color), TextPainter> _labels = {};

  @override
  void initState() {
    super.initState();
    _seen = List.of(widget.judgements);
    _ticker = createTicker(_onTick)..start();
  }

  TextPainter _text(String text, Color glow, double size) => TextPainter(
    text: TextSpan(
      text: text,
      style: AppTypography.mono(size: size, color: Colors.white, letterSpacing: 1.6).copyWith(
        fontWeight: FontWeight.w800,
        shadows: [Shadow(color: glow, blurRadius: 10), Shadow(color: glow.withValues(alpha: 0.6), blurRadius: 3)],
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void didUpdateWidget(covariant _PitchGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    final grades = widget.grades;
    for (var i = 0; i < widget.judgements.length && i < _seen.length; i++) {
      final judgement = widget.judgements[i];
      if (judgement != null && _seen[i] == null) {
        _judgedAt[i] = _wall;
        final grade = grades != null && i < grades.length ? grades[i] : null;
        final (color, text, size, count, pop) = switch (grade) {
          NoteGrade.perfect => (NoteGrade.perfect.color, t('¡PERFECTO!'), 13.0, 26, 0.7),
          NoteGrade.great => (NoteGrade.great.color, t('¡GENIAL!'), 12.0, 18, 0.45),
          NoteGrade.good => (NoteGrade.good.color, t('BIEN'), 10.5, 8, 0.2),
          NoteGrade.off => (
            NoteGrade.off.color,
            judgement == NoteJudgement.flat ? t('BAJO') : t('ALTO'),
            10.0,
            4,
            0.0,
          ),
          NoteGrade.miss => (NoteGrade.miss.color, t('SIN VOZ'), 10.0, 0, 0.0),
          null => switch (judgement) {
            NoteJudgement.correct => (AppColors.aqua, t('BIEN'), 10.0, 20, 0.2),
            NoteJudgement.sharp => (AppColors.sharp, t('ALTO'), 10.0, 8, 0.0),
            NoteJudgement.flat => (AppColors.flat, t('BAJO'), 10.0, 8, 0.0),
            NoteJudgement.missed => (AppColors.textTertiary, t('SIN VOZ'), 10.0, 0, 0.0),
          },
        };
        final pts = widget.notePoints != null && i < widget.notePoints!.length ? widget.notePoints![i] : 0;
        _hits.add(
          _Hit(
            i,
            color,
            _wall,
            [
              for (var k = 0; k < count; k++)
                _Spark(
                  _random.nextDouble() * 2 * math.pi,
                  40 + _random.nextDouble() * 90,
                  1.1 + _random.nextDouble() * 1.5,
                ),
            ],
            _text(text, color, size),
            points: pts > 0 ? _text('+$pts', color, 9) : null,
            pop: pop,
            stars: grade == NoteGrade.perfect,
          ),
        );
      }
    }
    _seen = List.of(widget.judgements);
    final bonus = widget.phraseBonus;
    if (bonus != null) {
      for (var i = 0; i < bonus.length; i++) {
        if (bonus[i] > 0 && _bannered.add(i)) {
          _banners.add(_Banner(_wall, _text('${t('¡FRASE PERFECTA!')}  +${bonus[i]}', AppColors.warning, 13)));
        }
      }
    }
  }

  TextPainter label(int midi, Color color) {
    return _labels.putIfAbsent(
      (midi, color),
      () => TextPainter(
        text: TextSpan(
          text: noteWithOctave(midi),
          style: AppTypography.mono(size: 8.5, color: color, letterSpacing: 0.2),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
  }

  /// Nota que suena en [time] (o null entre notas / antes de empezar).
  int? noteAt(double time) {
    for (var i = 0; i < widget.noteStarts.length; i++) {
      if (time >= widget.noteStarts[i] && time < widget.noteStarts[i] + widget.noteDurations[i]) return i;
    }
    return null;
  }

  void _onTick(Duration elapsed) {
    final wall = elapsed.inMicroseconds / 1e6;
    final dt = (wall - _wall).clamp(0.0, 0.1);
    _wall = wall;
    _t = widget.clock();
    _level += (widget.level.value - _level) * (1 - math.exp(-dt * 12));
    final ahead = noteAt(_t + 0.5) ?? noteAt(_t) ?? (_t < 0 ? 0 : widget.midiNotes.length - 1);
    final wanted = widget.midiNotes[ahead.clamp(0, widget.midiNotes.length - 1)].toDouble();
    _center = _center == null ? wanted : _center! + (wanted - _center!) * (1 - math.exp(-dt * 2.5));

    final live = widget.singing ? widget.liveMidi.value : null;
    if (live != null) {
      // Sigue a la voz casi al instante (constante de ~30 ms): el puntito
      // va pegado a lo que cantas, solo se alisa el temblor.
      _voice = _voice == null || _voiceAlpha < 0.05 ? live : _voice! + (live - _voice!) * (1 - math.exp(-dt * 34));
      _voiceAlpha += (1 - _voiceAlpha) * (1 - math.exp(-dt * 12));
    } else {
      _voiceAlpha += (0 - _voiceAlpha) * (1 - math.exp(-dt * 6));
    }
    // El microfono llega ~80 ms tarde: la voz se ubica donde se canto.
    if (_voice != null && _voiceAlpha > 0.05) _trail.add(_VoicePoint(_t - 0.08, _voice!, _voiceAlpha, _level));
    _trail.removeWhere((p) => _t - p.time > 3.5);

    // Sobre el rayo: tu voz suelta chispas.
    final sounding = noteAt(_t);
    if (sounding != null && _voice != null && _voiceAlpha > 0.5) {
      final off = (_voice! - widget.midiNotes[sounding]).abs() * 100;
      if (off <= 25 && _random.nextDouble() < 0.7) {
        final a = math.pi * (0.6 + 0.8 * _random.nextDouble());
        final speed = 40 + _random.nextDouble() * 70;
        _motes.add(
          _Mote(
            wall,
            _voice!,
            math.cos(a) * speed,
            -math.sin(a).abs() * speed * 0.8,
            _random.nextBool() ? AppColors.aqua : Colors.white,
          ),
        );
      }
    }
    _motes.removeWhere((m) => wall - m.born > 0.7);
    _hits.removeWhere((h) {
      final done = wall - h.t > 1.2;
      if (done) h.dispose();
      return done;
    });
    _banners.removeWhere((b) {
      final done = wall - b.t > 1.6;
      if (done) b.text.dispose();
      return done;
    });
    _repaint.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    for (final hit in _hits) {
      hit.dispose();
    }
    for (final banner in _banners) {
      banner.text.dispose();
    }
    for (final painter in _labels.values) {
      painter.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: 204,
        width: double.infinity,
        child: CustomPaint(painter: _GraphPainter(this)),
      ),
    );
  }
}

class _GraphPainter extends CustomPainter {
  _GraphPainter(this.s) : super(repaint: s._repaint);

  final _PitchGraphState s;
  final Paint _paint = Paint();

  static const _gutter = 50.0;
  static const _pps = 118.0; // pixeles por segundo
  static const _blend = 0.07; // segundos de curva entre notas

  @override
  void paint(Canvas canvas, Size size) {
    final notes = s.widget.midiNotes;
    if (notes.isEmpty) return;
    final starts = s.widget.noteStarts;
    final durs = s.widget.noteDurations;
    final w = size.width;
    final h = size.height;
    final t = s._t;

    // Se ven ~9 semitonos alrededor de la melodia: cada semitono ocupa
    // ~18 px y un cuarto de tono de desvio ya se nota a simple vista.
    final center = s._center ?? notes.first.toDouble();
    final lo = center - 4.5;
    final hi = center + 4.5;
    const top = 8.0;
    final bottom = h - 8;
    final semitonePx = (bottom - top) / (hi - lo);
    double yFor(double midi) => bottom - (midi - lo) * semitonePx;
    final nowX = _gutter + (w - _gutter) * 0.26;
    double xAt(double time) => nowX + (time - t) * _pps;
    double timeAt(double x) => t + (x - nowX) / _pps;

    // Altura de la melodia en cada instante: plano en cada nota y curva
    // suave entre notas (el camino del rayo).
    double midiAt(double time) {
      for (var i = 0; i < notes.length; i++) {
        final end = starts[i] + durs[i];
        if (time < end - _blend || i == notes.length - 1) {
          if (i > 0 && time < starts[i] + _blend) {
            final u = ((time - (starts[i] - _blend)) / (2 * _blend)).clamp(0.0, 1.0);
            final eased = u * u * (3 - 2 * u);
            return notes[i - 1] + (notes[i] - notes[i - 1]) * eased;
          }
          return notes[i].toDouble();
        }
      }
      return notes.last.toDouble();
    }

    // Fondo tipo "piano roll" (una fila por semitono) y, a la izquierda,
    // un teclado de piano vertical con el nombre y la octava de cada nota.
    // Se iluminan la tecla que hay que cantar y la que estas cantando.
    final targetIdx = s.noteAt(t);
    final targetMidi = targetIdx == null ? null : notes[targetIdx];
    final sungMidi = s._voice != null && s._voiceAlpha > 0.4 ? s._voice!.round() : null;
    _paint.style = PaintingStyle.fill;
    for (var m = lo.floor(); m <= hi.ceil(); m++) {
      final yTop = yFor(m + 0.5);
      final yBottom = yFor(m - 0.5);
      if (yBottom < 0 || yTop > h) continue;
      final natural = _naturals.contains(m % 12);
      _paint.color = natural ? Colors.white.withValues(alpha: 0.028) : Colors.black.withValues(alpha: 0.16);
      canvas.drawRect(Rect.fromLTRB(_gutter, yTop, w, yBottom), _paint);
      if (natural && m % 12 == 0) {
        _paint.color = Colors.white.withValues(alpha: 0.10);
        canvas.drawRect(Rect.fromLTWH(_gutter, yBottom - 0.5, w - _gutter, 1), _paint);
      }

      // Tecla.
      final key = Rect.fromLTRB(4, yTop + 0.5, _gutter - 6, yBottom - 0.5);
      final isTarget = m == targetMidi;
      final isSung = m == sungMidi;
      if (natural) {
        _paint.color = const Color(0xFFDCE3F5).withValues(alpha: 0.9);
        canvas.drawRRect(RRect.fromRectAndRadius(key, const Radius.circular(3)), _paint);
      } else {
        // Las negras son mas cortas: detras se ve el blanco de la tecla.
        _paint.color = const Color(0xFFDCE3F5).withValues(alpha: 0.9);
        canvas.drawRRect(RRect.fromRectAndRadius(key, const Radius.circular(3)), _paint);
        _paint.color = const Color(0xFF151A2C);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(key.left, key.top, key.left + key.width * 0.62, key.bottom),
            const Radius.circular(3),
          ),
          _paint,
        );
      }
      if (isTarget) {
        _paint.shader = const LinearGradient(colors: [AppColors.violet, AppColors.blue]).createShader(key);
        canvas.drawRRect(RRect.fromRectAndRadius(key, const Radius.circular(3)), _paint);
        _paint.shader = null;
      }
      if (isSung) {
        final off = targetMidi == null || s._voice == null ? 0.0 : ((s._voice! - targetMidi) * 100).abs();
        final c = targetMidi == null ? Colors.white : _accuracyColor(off);
        _paint.color = c.withValues(alpha: 0.28);
        canvas.drawRRect(RRect.fromRectAndRadius(key.inflate(3), const Radius.circular(5)), _paint);
        _paint.color = c.withValues(alpha: 0.85);
        canvas.drawRRect(RRect.fromRectAndRadius(key, const Radius.circular(3)), _paint);
      }
      if (natural || isTarget || isSung) {
        final y = yFor(m.toDouble());
        final dark = !(isTarget || (!natural && !isSung)) || isSung;
        final text = s.label(m, isTarget ? Colors.white : (dark ? const Color(0xFF1A2036) : Colors.white));
        if (key.height >= 9) text.paint(canvas, Offset(key.right - text.width - 3, y - text.height / 2));
      }
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(_gutter, 0, w - _gutter, h));

    final current = s.noteAt(t);

    // Notas: capsulas de luz con su nombre adentro. La que suena se va
    // llenando de luz a medida que la cantas; las cantadas quedan del color
    // del resultado.
    final capsuleH = (semitonePx * 0.86).clamp(14.0, 22.0);
    final grades = s.widget.grades;
    // Vas sobre el rayo: la nota que suena brilla mas.
    final hotVoice = s._voice;
    final hot = current != null && hotVoice != null && s._voiceAlpha >= 0.3 && ((hotVoice - midiAt(t)) * 100).abs() <= 35;
    for (var i = 0; i < notes.length; i++) {
      final x0 = xAt(starts[i]) + 2;
      final x1 = xAt(starts[i] + durs[i]) - 2;
      if (x1 < _gutter - 10 || x0 > w + 10) continue;
      final y = yFor(notes[i].toDouble());
      final judgement = s.widget.judgements[i];
      final active = i == current;
      final rect = Rect.fromLTRB(x0, y - capsuleH / 2, math.max(x0 + capsuleH, x1), y + capsuleH / 2);
      final rrect = RRect.fromRectAndRadius(rect, Radius.circular(capsuleH / 2));
      final perfect = grades != null && i < grades.length && grades[i] == NoteGrade.perfect;
      final judgedAt = s._judgedAt[i];
      final flash = judgedAt == null ? 0.0 : (1 - (s._wall - judgedAt) / 0.5).clamp(0.0, 1.0);
      final (top, bottom, glow) = perfect
          ? (const Color(0xFFFFF1B8), AppColors.warning, 0.75)
          : switch (judgement) {
        NoteJudgement.correct => (const Color(0xFFA8FFF0), AppColors.aqua, 0.55),
        NoteJudgement.sharp => (const Color(0xFFE6D2FF), AppColors.sharp, 0.35),
        NoteJudgement.flat => (const Color(0xFFCDE9FF), AppColors.flat, 0.35),
        NoteJudgement.missed => (AppColors.error.withValues(alpha: 0.35), AppColors.error.withValues(alpha: 0.2), 0.0),
        null =>
          active
              ? (AppColors.violet.withValues(alpha: 0.75), AppColors.blue.withValues(alpha: 0.6), 0.5)
              : (AppColors.violet.withValues(alpha: 0.58), AppColors.blueViolet.withValues(alpha: 0.38), 0.0),
      };
      if (glow > 0) {
        _paint.color = bottom.withValues(alpha: glow * 0.22);
        canvas.drawRRect(rrect.inflate(7 + 6 * flash), _paint);
        _paint.color = bottom.withValues(alpha: glow * 0.35);
        canvas.drawRRect(rrect.inflate(3), _paint);
      }
      if (active && hot && judgement == null) {
        final pulse = 0.5 + 0.5 * math.sin(s._wall * 10);
        _paint.color = AppColors.aqua.withValues(alpha: 0.16 + 0.12 * pulse);
        canvas.drawRRect(rrect.inflate(6 + 3 * pulse), _paint);
      }
      _paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, bottom],
      ).createShader(rect);
      canvas.drawRRect(rrect, _paint);
      _paint.shader = null;
      // Relleno de luz de la nota que suena: hasta la linea de "ahora".
      if (active && judgement == null) {
        final fillTo = nowX.clamp(rect.left, rect.right);
        canvas.save();
        canvas.clipRRect(rrect);
        _paint.shader = const LinearGradient(colors: [Color(0xFFBFF7FF), _beamColor]).createShader(rect);
        canvas.drawRect(Rect.fromLTRB(rect.left, rect.top, fillTo, rect.bottom), _paint);
        _paint.shader = null;
        canvas.restore();
      }
      // Brillo arriba (efecto vidrio) y borde fino.
      _paint.color = Colors.white.withValues(alpha: judgement == null && !active ? 0.18 : 0.4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(rect.left + capsuleH * 0.4, rect.top + 2, rect.right - capsuleH * 0.4, rect.top + 3.4),
          const Radius.circular(1),
        ),
        _paint,
      );
      _paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: active ? 0.5 : 0.14);
      canvas.drawRRect(rrect, _paint);
      _paint.style = PaintingStyle.fill;
      // Destello blanco al calificarse.
      if (flash > 0 && judgement != NoteJudgement.missed) {
        _paint.color = Colors.white.withValues(alpha: 0.55 * flash);
        canvas.drawRRect(rrect, _paint);
      }
      // Nombre adentro (oscuro sobre las capsulas encendidas).
      final bright =
          active ||
          judgement == NoteJudgement.correct ||
          judgement == NoteJudgement.sharp ||
          judgement == NoteJudgement.flat;
      final text = s.label(notes[i], bright ? const Color(0xFF06101A) : Colors.white);
      if (rect.width > text.width + 14) {
        text.paint(canvas, Offset(rect.left + 8, y - text.height / 2));
      } else {
        final above = s.label(notes[i], AppColors.textSecondary);
        above.paint(canvas, Offset(rect.left, rect.top - above.height - 2));
      }
    }

    // Rayo celeste: un tubo de luz que recorre la melodia. Lo que ya paso
    // se atenua; lo cantado toma el color del resultado.
    _paint
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < notes.length; i++) {
      final from = math.max(_gutter - 4, xAt(starts[i] - (i == 0 ? 0 : _blend)));
      final to = math.min(w + 4, xAt(starts[i] + durs[i] + (i == notes.length - 1 ? 0 : _blend)));
      if (to <= from) continue;
      final path = Path()..moveTo(from, yFor(midiAt(timeAt(from))));
      for (var x = from + 3; x < to; x += 3) {
        path.lineTo(x, yFor(midiAt(timeAt(x))));
      }
      path.lineTo(to, yFor(midiAt(timeAt(to))));
      final color = switch (s.widget.judgements[i]) {
        NoteJudgement.correct => AppColors.aqua,
        NoteJudgement.sharp => AppColors.sharp,
        NoteJudgement.flat => AppColors.flat,
        NoteJudgement.missed => AppColors.error,
        null => _beamColor,
      };
      final nowStop = ((nowX - from) / (to - from)).clamp(0.0, 1.0);
      Shader beam(Color c, double past, double future) => LinearGradient(
        colors: [
          c.withValues(alpha: past),
          c.withValues(alpha: past),
          c.withValues(alpha: future),
          c.withValues(alpha: future),
        ],
        stops: [0, nowStop, math.min(1, nowStop + 0.001), 1],
      ).createShader(Rect.fromLTRB(from, 0, to, h));
      // Zona afinada: una franja de +-25 cents alrededor del rayo. Si tu
      // voz va por adentro, la nota sale bien.
      _paint
        ..shader = beam(color, 0.04, 0.13)
        ..strokeWidth = math.max(8, semitonePx * 0.7)
        ..strokeCap = StrokeCap.butt;
      canvas.drawPath(path, _paint);
      _paint
        ..shader = beam(color, 0.06, 0.18)
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(path, _paint);
      _paint
        ..shader = beam(color, 0.14, 0.42)
        ..strokeWidth = 5;
      canvas.drawPath(path, _paint);
      _paint
        ..shader = beam(Color.lerp(color, Colors.white, 0.55)!, 0.35, 0.9)
        ..strokeWidth = 1.8;
      canvas.drawPath(path, _paint);
    }
    _paint
      ..shader = null
      ..style = PaintingStyle.fill;

    // Linea de "ahora".
    _paint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.white.withValues(alpha: 0),
        Colors.white.withValues(alpha: 0.28),
        Colors.white.withValues(alpha: 0),
      ],
    ).createShader(Rect.fromLTWH(nowX - 1, 0, 2, h));
    canvas.drawRect(Rect.fromLTWH(nowX - 0.75, 0, 1.5, h), _paint);
    _paint.shader = null;
    _paint.color = Colors.white.withValues(alpha: 0.55);
    canvas.drawPath(
      Path()
        ..moveTo(nowX - 5, 0)
        ..lineTo(nowX + 5, 0)
        ..lineTo(nowX, 6)
        ..close(),
      _paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(nowX - 5, h)
        ..lineTo(nowX + 5, h)
        ..lineTo(nowX, h - 6)
        ..close(),
      _paint,
    );

    // Tu voz: una cinta de luz encima del rayo. Su color es la precision
    // en cada instante (aqua = sobre el rayo, ambar = cerca, rosa = lejos) y
    // su grosor, el volumen con el que cantas.
    final trail = s._trail;
    _paint
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (var pass = 0; pass < 3; pass++) {
      for (var k = 1; k < trail.length; k++) {
        final p = trail[k - 1];
        final q = trail[k];
        if ((p.midi - q.midi).abs() > 2.5 || q.time - p.time > 0.12) continue;
        final x0 = xAt(p.time);
        final x1 = xAt(q.time);
        if (x1 < _gutter) continue;
        final inNote = s.noteAt(q.time) != null;
        final off = ((q.midi - midiAt(q.time)) * 100).abs();
        final color = inNote ? _accuracyColor(off) : Colors.white;
        final age = ((t - q.time) / 3.5).clamp(0.0, 1.0);
        final a = q.alpha * (1 - age * 0.6);
        final width = 2.2 + 3.2 * q.level;
        switch (pass) {
          case 0:
            _paint
              ..strokeWidth = width * 4.5
              ..color = color.withValues(alpha: 0.10 * a);
          case 1:
            _paint
              ..strokeWidth = width * 2.2
              ..color = color.withValues(alpha: 0.28 * a);
          default:
            _paint
              ..strokeWidth = width
              ..color = Color.lerp(color, Colors.white, 0.4)!.withValues(alpha: a);
        }
        canvas.drawLine(Offset(x0, yFor(p.midi)), Offset(x1, yFor(q.midi)), _paint);
      }
    }
    _paint
      ..style = PaintingStyle.fill
      ..maskFilter = null;

    // Cabeza del rayo en "ahora" y cabeza de tu voz.
    final headMidi = midiAt(t);
    final headY = yFor(headMidi);
    final voice = s._voice;
    final va = s._voiceAlpha;
    final cents = voice == null || va < 0.3 || current == null ? null : (voice - headMidi) * 100;
    final onBeam = cents != null && cents.abs() <= 35;
    final flare = (onBeam ? 30.0 : 16.0) + 3 * math.sin(s._wall * 6);
    _paint.shader = RadialGradient(
      colors: [
        (onBeam ? Colors.white : _beamColor).withValues(alpha: onBeam ? 0.85 : 0.55),
        _beamColor.withValues(alpha: 0),
      ],
    ).createShader(Rect.fromCircle(center: Offset(nowX, headY), radius: flare));
    canvas.drawCircle(Offset(nowX, headY), flare, _paint);
    _paint.shader = null;

    if (current != null && (voice == null || va < 0.3)) {
      // Nota sonando y todavia sin voz: aro que late donde hay que cantar.
      final pulse = 0.5 + 0.5 * math.sin(s._wall * 6);
      _paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.3 + 0.4 * pulse);
      canvas.drawCircle(Offset(nowX, headY), 11 + 5 * pulse, _paint);
      _paint.style = PaintingStyle.fill;
    }
    if (voice != null && va > 0.03) {
      final center = Offset(nowX, yFor(voice));
      final color = cents == null ? Colors.white : _accuracyColor(cents.abs());
      final halo = 14 + 12 * s._level;
      _paint.shader = RadialGradient(
        colors: [
          color.withValues(alpha: 0.75 * va),
          color.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: halo));
      canvas.drawCircle(center, halo, _paint);
      _paint.shader = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        colors: [Colors.white, Color.lerp(color, Colors.white, 0.35)!, color],
        stops: const [0, 0.45, 1],
      ).createShader(Rect.fromCircle(center: center, radius: 6.5));
      canvas.drawCircle(center, 6.5, _paint);
      _paint
        ..shader = null
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.6 * va);
      canvas.drawCircle(center, 9.5 + 3 * s._level, _paint);
      _paint.style = PaintingStyle.fill;
      if (va > 0.5) {
        // Burbuja: que nota (y octava) estas cantando.
        final name = s.label(voice.round(), const Color(0xFF06101A));
        final bubble = RRect.fromRectAndRadius(
          Rect.fromLTWH(center.dx + 12, center.dy - name.height - 16, name.width + 12, name.height + 6),
          const Radius.circular(8),
        );
        _paint.color = color.withValues(alpha: 0.92 * va);
        canvas.drawRRect(bubble, _paint);
        name.paint(canvas, Offset(bubble.left + 6, bubble.top + 3));
      }
    }

    // Chispas de tu voz y aro que late cuando vas sobre el rayo.
    for (final mote in s._motes) {
      final age = s._wall - mote.born;
      final life = (1 - age / 0.7).clamp(0.0, 1.0);
      final p = Offset(nowX + mote.vx * age, yFor(mote.midi) + mote.vy * age + 60 * age * age);
      _paint.color = mote.color.withValues(alpha: 0.25 * life);
      canvas.drawCircle(p, 4 * life, _paint);
      _paint.color = Colors.white.withValues(alpha: life);
      canvas.drawCircle(p, 1.4 * life + 0.3, _paint);
    }
    if (onBeam && voice != null) {
      final phase = (s._wall * 1.6) % 1.0;
      _paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = AppColors.aqua.withValues(alpha: 0.7 * (1 - phase));
      canvas.drawCircle(Offset(nowX, yFor(voice)), 8 + 22 * phase, _paint);
      _paint.style = PaintingStyle.fill;
    }

    // Aciertos: anillo y chispas sobre la nota.
    for (final hit in s._hits) {
      final age = s._wall - hit.t;
      final i = hit.index;
      final center = Offset(xAt(starts[i] + durs[i] / 2), yFor(notes[i].toDouble()));
      final width = durs[i] * _pps;
      final ring = (age / 0.6).clamp(0.0, 1.0);
      if (hit.sparks.isEmpty) {
        // Nota sin cantar: solo el cartel.
        final at = center + Offset(-hit.label.width / 2, -26);
        final alpha = age < 0.8 ? 0.8 : (0.8 - (age - 0.8) * 2).clamp(0.0, 0.8);
        canvas.saveLayer((at & hit.label.size).inflate(12), Paint()..color = Colors.white.withValues(alpha: alpha));
        hit.label.paint(canvas, at);
        canvas.restore();
        continue;
      }
      _paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * (1 - ring) + 0.4
        ..color = hit.color.withValues(alpha: 1 - ring);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: center, width: width + 30 * ring, height: 18 + 22 * ring),
          const Radius.circular(14),
        ),
        _paint,
      );
      _paint.style = PaintingStyle.fill;
      final rise = Curves.easeOutCubic.transform((age / 1.2).clamp(0.0, 1.0));
      final labelAlpha = age < 0.8 ? 1.0 : (1 - (age - 0.8) / 0.4).clamp(0.0, 1.0);
      // El cartel entra grande y se acomoda (rebote); "+puntos" debajo.
      final pop = hit.pop <= 0 ? 1.0 : 1 + hit.pop * (1 - Curves.easeOutBack.transform((age / 0.35).clamp(0.0, 1.0)));
      final sub = hit.points;
      final blockH = hit.label.height + (sub == null ? 0 : sub.height);
      final blockW = math.max(hit.label.width, sub?.width ?? 0);
      final topY = math.max(2.0 + blockH * (pop - 1) / 2, center.dy - 26 - 22 * rise - (sub?.height ?? 0));
      final box = Rect.fromLTWH(center.dx - blockW / 2, topY, blockW, blockH);
      canvas.saveLayer(
        Rect.fromCenter(center: box.center, width: box.width * pop, height: box.height * pop).inflate(14),
        Paint()..color = Colors.white.withValues(alpha: labelAlpha),
      );
      canvas.translate(box.center.dx, box.center.dy);
      canvas.scale(pop);
      canvas.translate(-box.center.dx, -box.center.dy);
      hit.label.paint(canvas, Offset(center.dx - hit.label.width / 2, topY));
      sub?.paint(canvas, Offset(center.dx - sub.width / 2, topY + hit.label.height));
      canvas.restore();
      final life = (1 - age / 0.9).clamp(0.0, 1.0);
      for (final spark in hit.sparks) {
        final d = spark.speed * Curves.easeOutCubic.transform((age / 0.9).clamp(0.0, 1.0));
        final p = center + Offset(math.cos(spark.angle) * d * 1.4, math.sin(spark.angle) * d * 0.6);
        if (hit.stars) {
          // Nota perfecta: estrellitas doradas que giran.
          _paint.color = hit.color.withValues(alpha: 0.35 * life);
          canvas.drawCircle(p, spark.size * 3.2 * life, _paint);
          _paint.color = Color.lerp(Colors.white, hit.color, 0.35)!.withValues(alpha: life);
          canvas.drawPath(starPath(p, spark.size * 2.6 * life + 0.5, rotation: spark.angle + age * 6), _paint);
        } else {
          _paint.color = hit.color.withValues(alpha: 0.3 * life);
          canvas.drawCircle(p, spark.size * 3 * life, _paint);
          _paint.color = Colors.white.withValues(alpha: life);
          canvas.drawCircle(p, spark.size * life, _paint);
        }
      }
    }

    // Frase perfecta: cartel dorado arriba al centro.
    for (final banner in s._banners) {
      final age = s._wall - banner.t;
      final pop = 1 + 0.6 * (1 - Curves.easeOutBack.transform((age / 0.4).clamp(0.0, 1.0)));
      final alpha = age < 1.1 ? 1.0 : (1 - (age - 1.1) / 0.5).clamp(0.0, 1.0);
      final text = banner.text;
      final scale = math.min(pop, (w - _gutter - 24) / text.width);
      final c = Offset(_gutter + (w - _gutter) / 2, 14 + text.height / 2);
      final pill = RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: text.width + 24, height: text.height + 10),
        const Radius.circular(20),
      );
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(scale);
      canvas.translate(-c.dx, -c.dy);
      _paint.color = const Color(0xFF151024).withValues(alpha: 0.85 * alpha);
      canvas.drawRRect(pill, _paint);
      _paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = AppColors.warning.withValues(alpha: 0.8 * alpha);
      canvas.drawRRect(pill, _paint);
      _paint.style = PaintingStyle.fill;
      canvas.saveLayer(pill.outerRect.inflate(8), Paint()..color = Colors.white.withValues(alpha: alpha));
      text.paint(canvas, c - Offset(text.width / 2, text.height / 2));
      canvas.restore();
      canvas.restore();
    }
    canvas.restore();

    // Las notas entran y salen fundiendose en los bordes.
    const panel = Color(0xFF080B18);
    final left = Rect.fromLTWH(_gutter, 0, 26, h);
    canvas.drawRect(
      left,
      Paint()..shader = LinearGradient(colors: [panel, panel.withValues(alpha: 0)]).createShader(left),
    );
    final right = Rect.fromLTWH(w - 30, 0, 30, h);
    canvas.drawRect(
      right,
      Paint()..shader = LinearGradient(colors: [panel.withValues(alpha: 0), panel]).createShader(right),
    );
  }

  @override
  bool shouldRepaint(covariant _GraphPainter oldDelegate) => oldDelegate.s != s;
}

/// Letra: la silaba actual se llena de izquierda a derecha al ritmo de la
/// nota; las cantadas quedan encendidas y las que vienen tenues.
class KaraokeLyrics extends StatelessWidget {
  const KaraokeLyrics({
    super.key,
    required this.lyrics,
    required this.currentIndex,
    required this.judgements,
    required this.singing,
    required this.durations,
  });

  final List<String> lyrics;
  final int currentIndex;
  final List<NoteJudgement?> judgements;
  final bool singing;
  final List<double> durations;

  @override
  Widget build(BuildContext context) {
    final start = (currentIndex - 2).clamp(0, lyrics.length);
    final end = (currentIndex + 5).clamp(0, lyrics.length);
    final base = AppTypography.serifItalic(size: 24, color: Colors.white);
    return SizedBox(
      height: 36,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = start; i < end; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: i < currentIndex || judgements[i] != null
                    ? Text(lyrics[i], style: base.copyWith(color: AppColors.aqua))
                    : i == currentIndex && singing
                    ? _FillingSyllable(
                        key: ValueKey(i),
                        text: lyrics[i],
                        style: base,
                        duration: Duration(milliseconds: (durations[i] * 1000).round()),
                      )
                    : Text(lyrics[i], style: base.copyWith(color: Colors.white.withValues(alpha: 0.4))),
              ),
          ],
        ),
      ),
    );
  }
}

class _FillingSyllable extends StatelessWidget {
  const _FillingSyllable({super.key, required this.text, required this.style, required this.duration});

  final String text;
  final TextStyle style;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      builder: (context, t, _) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) => LinearGradient(
          colors: const [_beamColor, Colors.white, Colors.white70, Colors.white70],
          stops: [0, t, t, 1],
        ).createShader(bounds),
        child: Text(
          text,
          style: style.copyWith(shadows: [Shadow(color: _beamColor.withValues(alpha: 0.6), blurRadius: 14)]),
        ),
      ),
    );
  }
}

/// Cartel grande que dice en todo momento que hacer: PREPARATE, CANTA,
/// SUBI, BAJA o AFINADO, con un medidor debajo (el punto tiene que quedar
/// en la franja del centro).
class TuningHint extends StatelessWidget {
  const TuningHint({
    super.key,
    required this.liveMidi,
    required this.targetMidi,
    required this.singing,
    this.waitLabel,
  });

  final ValueListenable<double?> liveMidi;

  /// Que decir entre notas mientras se canta (por defecto PREPARATE).
  final String? waitLabel;

  /// Nota que suena ahora; null entre notas o antes de empezar.
  final double? targetMidi;
  final bool singing;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double?>(
      valueListenable: liveMidi,
      builder: (context, live, _) {
        final target = targetMidi;
        final cents = live == null || target == null ? null : (live - target) * 100;
        final (key, text, icon, color) = _state(cents);
        final showMeter = singing && target != null;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, animation) => ScaleTransition(
            scale: Tween(begin: 0.88, end: 1.0).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutBack)),
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: Container(
            key: ValueKey(key),
            padding: const EdgeInsets.fromLTRB(18, 9, 18, 9),
            decoration: BoxDecoration(
              color: const Color(0xFF070912).withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: color.withValues(alpha: 0.7), width: 1.2),
              boxShadow: [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 22)],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 18, color: color),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.mono(size: 13, color: Colors.white, letterSpacing: 2.2).copyWith(
                          fontWeight: FontWeight.w800,
                          shadows: [Shadow(color: color, blurRadius: 12)],
                        ),
                      ),
                    ),
                  ],
                ),
                if (showMeter) ...[const SizedBox(height: 7), _Meter(cents: cents, color: color)],
              ],
            ),
          ),
        );
      },
    );
  }

  (String, String, IconData, Color) _state(double? cents) {
    if (!singing) return ('idle', t('PREPARATE'), Icons.graphic_eq, AppColors.textSecondary);
    if (targetMidi == null) return ('wait', waitLabel ?? t('PREPARATE'), Icons.music_note, AppColors.violet);
    if (cents == null) return ('sing', t('CANTA'), Icons.mic, Colors.white);
    if (cents.abs() <= 35) return ('ok', t('AFINADO'), Icons.check_circle, AppColors.aqua);
    final near = cents.abs() <= 65;
    final color = near ? AppColors.warning : _far;
    if (cents < 0) return ('up-$near', near ? t('SUBI UN POCO') : t('SUBI'), Icons.arrow_upward, color);
    return ('down-$near', near ? t('BAJA UN POCO') : t('BAJA'), Icons.arrow_downward, color);
  }
}

/// Medidor horizontal: franja verde en el centro y un punto que se mueve
/// segun cuanto te desvias (izquierda = bajo, derecha = alto).
class _Meter extends StatelessWidget {
  const _Meter({required this.cents, required this.color});
  final double? cents;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const width = 170.0;
    final c = cents;
    final x = c == null ? width / 2 : width / 2 + (c.clamp(-100.0, 100.0) / 100) * (width / 2 - 6);
    return SizedBox(
      width: width,
      height: 10,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 3.5,
            child: Container(
              height: 3,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                gradient: LinearGradient(
                  colors: [
                    _far.withValues(alpha: 0.5),
                    AppColors.warning.withValues(alpha: 0.5),
                    AppColors.aqua,
                    AppColors.warning.withValues(alpha: 0.5),
                    _far.withValues(alpha: 0.5),
                  ],
                  stops: const [0, 0.3, 0.5, 0.7, 1],
                ),
              ),
            ),
          ),
          Positioned(
            left: width / 2 - 1,
            top: 0,
            child: Container(width: 2, height: 10, color: Colors.white.withValues(alpha: 0.7)),
          ),
          if (c != null)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 90),
              left: x - 5,
              top: 0,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: [BoxShadow(color: color, blurRadius: 8, spreadRadius: 1)],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Brillo en los bordes de la pantalla que respira con el volumen de la voz.
class VoiceAura extends StatefulWidget {
  const VoiceAura({super.key, required this.level});

  final ValueListenable<double> level;

  @override
  State<VoiceAura> createState() => _VoiceAuraState();
}

class _VoiceAuraState extends State<VoiceAura> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _value = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) {
      final next = _value.value + (widget.level.value - _value.value) * 0.18;
      // Solo repinta si cambia algo visible.
      if ((next - _value.value).abs() > 0.004 || (next < 0.004 && _value.value != 0)) {
        _value.value = next < 0.004 ? 0 : next;
      }
    })..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(child: CustomPaint(painter: _AuraPainter(_value))),
    );
  }
}

class _AuraPainter extends CustomPainter {
  _AuraPainter(this.value) : super(repaint: value);
  final ValueNotifier<double> value;

  @override
  void paint(Canvas canvas, Size size) {
    final v = value.value;
    if (v <= 0) return;
    final depth = 30 + 60 * v;
    final color = Color.lerp(AppColors.violet, AppColors.aqua, v)!;
    void edge(Rect r, Alignment begin, Alignment end) {
      canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            begin: begin,
            end: end,
            colors: [
              color.withValues(alpha: 0.35 * v),
              color.withValues(alpha: 0),
            ],
          ).createShader(r),
      );
    }

    edge(Rect.fromLTWH(0, 0, depth, size.height), Alignment.centerLeft, Alignment.centerRight);
    edge(Rect.fromLTWH(size.width - depth, 0, depth, size.height), Alignment.centerRight, Alignment.centerLeft);
  }

  @override
  bool shouldRepaint(covariant _AuraPainter oldDelegate) => false;
}
