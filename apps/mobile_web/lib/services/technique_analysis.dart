import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';

import 'melody_session.dart';
import 'technique_academy.dart';

/// Una medicion de la tecnica: que se midio, el valor y si cumple.
class TechMetric {
  const TechMetric(this.label, this.value, {this.ok});
  final String label;
  final String value;

  /// true cumple, false a mejorar, null informativo.
  final bool? ok;
}

class TechniqueReport {
  const TechniqueReport({this.metrics = const [], this.tips = const [], this.notes = const [], this.goalMet});
  final List<TechMetric> metrics;

  /// Correcciones concretas (textos base en espanol).
  final List<String> tips;

  /// Avisos: datos insuficientes, lo que no se puede medir.
  final List<String> notes;

  /// Si se cumplio el objetivo medible de la tecnica (null: no se pudo medir).
  final bool? goalMet;
}

/// Lectura cruda de volumen: instante (ms) y nivel RMS 0..1.
typedef LevelPoint = (double t, double rms);

String _f(double v, [int d = 1]) => v.toStringAsFixed(d).replaceAll('.', ',');

double _median(List<double> v) {
  if (v.isEmpty) return 0;
  final s = [...v]..sort();
  return s[s.length ~/ 2];
}

double _std(List<double> v) {
  if (v.length < 2) return 0;
  final m = v.reduce((a, b) => a + b) / v.length;
  return math.sqrt(v.map((x) => (x - m) * (x - m)).reduce((a, b) => a + b) / v.length);
}

/// Puntos de voz dentro de [from, to] (corrigiendo la latencia).
List<VoicePoint> _within(List<VoicePoint> raw, double from, double to) => [
  for (final p in raw)
    if (p.$1 - voiceLatencyMs >= from && p.$1 - voiceLatencyMs <= to) p,
];

/// Sin lecturas sueltas (errores de octava del detector): solo las que
/// quedan a menos de 2 semitonos de la mediana.
List<VoicePoint> _clean(List<VoicePoint> pts) {
  if (pts.length < 3) return pts;
  final m = _median([for (final p in pts) p.$2]);
  return [
    for (final p in pts)
      if ((p.$2 - m).abs() <= 2) p,
  ];
}

/// Vibrato de una nota sostenida: velocidad (Hz), semiamplitud (cents) y
/// regularidad (variacion de los semiperiodos). null si no alcanza.
(double rate, double extent, double irregularity)? vibratoOf(List<VoicePoint> input) {
  final pts = _clean(input);
  if (pts.length < 20) return null;
  final span = (pts.last.$1 - pts.first.$1) / 1000;
  if (span < 0.9) return null;
  // Se quita la tendencia lenta con un promedio movil de ~300 ms.
  final resid = <double>[];
  final times = <double>[];
  var lo = 0, hi = 0;
  var sum = 0.0;
  for (var i = 0; i < pts.length; i++) {
    final t = pts[i].$1;
    while (hi < pts.length && pts[hi].$1 <= t + 150) {
      sum += pts[hi].$2;
      hi++;
    }
    while (pts[lo].$1 < t - 150) {
      sum -= pts[lo].$2;
      lo++;
    }
    resid.add(pts[i].$2 - sum / (hi - lo));
    times.add(t);
  }
  final rms = math.sqrt(resid.map((r) => r * r).reduce((a, b) => a + b) / resid.length);
  final extent = rms * math.sqrt2 * 100;
  // Cruces por cero con histeresis de 3 cents.
  final crossings = <double>[];
  var sign = 0;
  for (var i = 0; i < resid.length; i++) {
    final r = resid[i] * 100;
    final s = r > 3 ? 1 : (r < -3 ? -1 : 0);
    if (s != 0 && s != sign) {
      if (sign != 0) crossings.add(times[i]);
      sign = s;
    }
  }
  if (crossings.length < 3) return (0, extent, 0);
  final rate = (crossings.length - 1) / 2 / ((crossings.last - crossings.first) / 1000);
  final halves = [for (var i = 1; i < crossings.length; i++) crossings[i] - crossings[i - 1]];
  final mean = halves.reduce((a, b) => a + b) / halves.length;
  return (rate, extent, _std(halves) / mean);
}

/// Analiza una vuelta de ejercicio de la academia con las mediciones que
/// tiene sentido hacer para esa tecnica.
TechniqueReport analyzeTechnique({
  required Technique tech,
  required TechExercise exercise,
  required List<MelodySegment> segments,
  required List<VoicePoint> raw,
  required List<LevelPoint> levels,
  required ExerciseScore score,
}) {
  final metrics = <TechMetric>[];
  final tips = <String>[];
  final notes = <String>[];
  final goals = <bool>[];

  if (tech.notMeasured != null) notes.add(tech.notMeasured!);
  if (raw.length < 15 || segments.isEmpty) {
    notes.add('No se escuchó suficiente voz para analizar la técnica. Cantá más cerca del micrófono y repetí.');
    return TechniqueReport(notes: notes);
  }

  // Frases "tu turno": de la primera a la ultima nota de cada vuelta.
  final rounds = <int, List<MelodySegment>>{};
  for (final s in segments) {
    rounds.putIfAbsent(s.round, () => []).add(s);
  }
  final longs = segments.where((s) => s.end - s.start >= 1500).toList();

  for (final m in tech.measures) {
    switch (m) {
      case TechMeasure.vibrato:
        final found = <(double, double, double)>[];
        for (final s in longs) {
          final v = vibratoOf(_within(raw, s.start + 400, s.end - 100));
          if (v != null) found.add(v);
        }
        if (found.isEmpty) {
          notes.add('No hubo suficiente nota sostenida para medir el vibrato (hace falta al menos 1 segundo en la misma nota).');
          break;
        }
        final ext = _median([for (final v in found) v.$2]);
        final rate = _median([for (final v in found) v.$1]);
        final irr = _median([for (final v in found) v.$3]);
        if (ext < 15 || rate == 0) {
          metrics.add(const TechMetric('Vibrato', 'Nota recta (todavía no aparece)', ok: false));
          tips.add('Todavía no aparece vibrato: sostené la nota relajada y soltá la mandíbula; no lo fuerces moviendo la garganta.');
          goals.add(false);
          break;
        }
        metrics.add(TechMetric('Velocidad del vibrato', '${_f(rate)} ondas/s', ok: rate >= 4.5 && rate <= 7.5));
        metrics.add(TechMetric('Amplitud', '±${ext.round()} cents', ok: ext <= 150));
        metrics.add(TechMetric('Regularidad', irr < 0.35 ? 'Pareja' : 'Irregular', ok: irr < 0.35));
        final good = rate >= 4.5 && rate <= 7.5 && ext <= 150 && irr < 0.45;
        goals.add(good);
        if (rate > 7.5) {
          tips.add('La ondulación es muy rápida (trémolo): relajá garganta y mandíbula y bajá un poco el volumen.');
        } else if (rate < 4.5) {
          tips.add('La ondulación es lenta y ancha: dale más apoyo de aire y menos peso a la voz.');
        } else if (ext > 150) {
          tips.add('El vibrato es muy ancho: cantá un poco más suave para achicarlo.');
        } else if (irr >= 0.35) {
          tips.add('El vibrato va y viene: sostené el aire parejo para que sea regular.');
        } else {
          tips.add('Vibrato natural: velocidad y amplitud dentro de lo habitual. Probá el siguiente nivel.');
        }

      case TechMeasure.dynamics:
        final shape = exercise.dyn;
        if (shape != null) {
          final s = longs.isEmpty ? null : longs.first;
          final pts = s == null
              ? <LevelPoint>[]
              : [
                  for (final l in levels)
                    if (l.$1 >= s.start && l.$1 <= s.end && l.$2 > 0.004) l,
                ];
          if (pts.length < 12) {
            notes.add('No hubo suficiente sonido sostenido para medir el volumen.');
            break;
          }
          double db(double r) => 20 * math.log(r) / math.ln10;
          final third = pts.length ~/ 3;
          double avg(Iterable<LevelPoint> p) => p.map((e) => db(e.$2)).reduce((a, b) => a + b) / p.length;
          final a = avg(pts.take(third)), b = avg(pts.skip(third).take(third)), c = avg(pts.skip(2 * third));
          final all = [for (final p in pts) db(p.$2)]..sort();
          final range = all[(all.length * 0.9).floor().clamp(0, all.length - 1)] - all[(all.length * 0.1).floor()];
          metrics.add(TechMetric('Rango de volumen', '${range.round()} dB', ok: range >= 6));
          final ok = switch (shape) {
            DynShape.cresc => c - a >= 5,
            DynShape.dim => a - c >= 5,
            DynShape.messa => b - a >= 4 && b - c >= 4,
          };
          metrics.add(TechMetric('Forma del volumen', ok ? 'Lograda' : 'Poco marcada', ok: ok));
          goals.add(ok);
          if (!ok) {
            tips.add(switch (shape) {
              DynShape.cresc => 'Empezá más suave para que el crecimiento se note.',
              DynShape.dim => 'Empezá más firme y apagá de a poco hasta casi un susurro.',
              DynShape.messa => 'Exagerá: muy suave al principio y al final, y fuerte en el medio.',
            });
          }
          // La afinacion no deberia moverse con el volumen.
          final p = s == null ? <VoicePoint>[] : _clean(_within(raw, s.start + 300, s.end));
          if (p.length >= 10) {
            final drift = _std([for (final x in p) x.$2]) * 100;
            metrics.add(TechMetric('Afinación durante el cambio', '±${drift.round()} cents', ok: drift <= 35));
            if (drift > 35) tips.add('La afinación se mueve al cambiar el volumen: cambiá el volumen con el aire, no con la garganta.');
          }
        } else {
          // Volumen parejo nota a nota (pecho, belting, fraseo).
          final perNote = <double>[];
          for (final s in segments) {
            final v = [
              for (final l in levels)
                if (l.$1 >= s.start + 60 && l.$1 <= s.end && l.$2 > 0.004) l.$2,
            ];
            if (v.length >= 2) perNote.add(20 * math.log(v.reduce((a, b) => a + b) / v.length) / math.ln10);
          }
          if (perNote.length < 3) break;
          final spread = _std(perNote);
          metrics.add(TechMetric('Volumen entre notas', spread <= 4 ? 'Parejo' : '±${spread.round()} dB', ok: spread <= 4));
          if (spread > 4) tips.add('El volumen cambia mucho de nota a nota: apoyá el aire para que todas suenen igual de presentes.');
        }

      case TechMeasure.sustain:
        if (longs.isEmpty) break;
        final ratios = <double>[];
        var best = 0.0, target = 0.0;
        for (final s in longs) {
          final p = _within(raw, s.start, s.end);
          var run = 0.0, longest = 0.0;
          for (var i = 1; i < p.length; i++) {
            final dt = p[i].$1 - p[i - 1].$1;
            run = dt < 150 ? run + dt : 0;
            longest = math.max(longest, run);
          }
          ratios.add(longest / (s.end - s.start));
          if (longest > best) {
            best = longest;
            target = s.end - s.start;
          }
        }
        final r = ratios.reduce(math.max);
        metrics.add(TechMetric('Nota sostenida', '${_f(best / 1000)} de ${_f(target / 1000)} s', ok: r >= 0.85));
        goals.add(r >= 0.85);
        if (r < 0.85) tips.add('Se corta antes de tiempo: respirá más profundo (costillas y panza) y soltá el aire más despacio.');
        final devs = <double>[
          for (final s in longs)
            for (final p in _clean(_within(raw, s.start + 300, s.end))) p.$2 - s.midi,
        ];
        if (devs.length >= 10) {
          final st = _std(devs) * 100;
          metrics.add(TechMetric('Estabilidad de la nota', '±${st.round()} cents', ok: st <= 30));
        }

      case TechMeasure.glide:
        var boundaries = 0, glided = 0;
        for (final segs in rounds.values) {
          for (var i = 1; i < segs.length; i++) {
            final a = segs[i - 1].midi, b = segs[i].midi;
            if ((a - b).abs() < 3) continue;
            boundaries++;
            final lo = math.min(a, b) + 0.6, hi = math.max(a, b) - 0.6;
            final mid = _within(raw, segs[i].start - 350, segs[i].start + 350);
            if (mid.where((p) => p.$2 > lo && p.$2 < hi).length >= 2) glided++;
          }
        }
        if (boundaries == 0) break;
        final ok = glided / boundaries >= 0.6;
        metrics.add(TechMetric('Deslizamiento', 'En $glided de $boundaries saltos', ok: ok));
        goals.add(ok);
        if (!ok) tips.add('Saltaste entre las notas en vez de deslizar: pasá por todas las alturas del medio, como una sirena.');

      case TechMeasure.breaks:
        var cracks = 0;
        var lastCrack = -1e9;
        for (var i = 1; i < raw.length; i++) {
          final p = raw[i - 1], q = raw[i];
          if (q.$1 - p.$1 > 80) continue;
          final sp = _segAt(segments, p.$1 - voiceLatencyMs), sq = _segAt(segments, q.$1 - voiceLatencyMs);
          if (sp == null || sq == null) continue;
          final expected = (sq.midi - sp.midi).toDouble();
          final jump = ((q.$2 - p.$2) - expected).abs();
          // Saltos de una octava casi exacta suelen ser errores del detector.
          final octave = ((q.$2 - p.$2).abs() - 12).abs() < 0.7;
          if (jump > 2.5 && !octave && q.$1 - lastCrack > 300) {
            cracks++;
            lastCrack = q.$1;
          }
        }
        metrics.add(TechMetric('Quiebres de registro', cracks == 0 ? 'No se detectaron' : '$cracks posibles', ok: cracks <= 1));
        goals.add(cracks <= 1);
        if (cracks > 1) {
          tips.add('Hubo saltos bruscos de afinación (quiebres): en la zona de cambio bajá el volumen y achicá la voz; usá "ng" o "u".');
        }

      case TechMeasure.articulation:
        // Fraccion de cada nota con voz: staccato pide notas cortas.
        final fill = <double>[];
        var cuts = 0, joins = 0;
        for (final segs in rounds.values) {
          for (var i = 0; i < segs.length; i++) {
            final s = segs[i];
            final p = _within(raw, s.start, s.end);
            if (p.isEmpty) continue;
            fill.add(math.min(1, (p.last.$1 - p.first.$1 + 40) / (s.end - s.start)));
            if (i > 0) {
              final gap = _within(raw, s.start - 120, s.start + 60);
              var maxDt = 0.0;
              for (var k = 1; k < gap.length; k++) {
                maxDt = math.max(maxDt, gap[k].$1 - gap[k - 1].$1);
              }
              if (gap.length < 3 || maxDt > 90) {
                cuts++;
              } else {
                joins++;
              }
            }
          }
        }
        if (fill.isEmpty) break;
        if (exercise.staccato) {
          final short = fill.where((f) => f <= 0.7).length;
          final ok = short / fill.length >= 0.6;
          metrics.add(TechMetric('Notas cortas y separadas', '$short de ${fill.length}', ok: ok));
          goals.add(ok);
          if (!ok) tips.add('Las notas quedan largas: cortalas antes, con un "ja" rápido desde la panza.');
        } else if (cuts + joins > 0) {
          final ok = cuts <= (cuts + joins) * 0.25;
          metrics.add(TechMetric('Ligado entre notas', cuts == 0 ? 'Sin cortes' : '$cuts cortes', ok: ok));
          goals.add(ok);
          if (!ok) tips.add('Se corta el sonido entre notas: mantené el aire fluyendo y pasá de una nota a otra sin frenar.');
        }

      case TechMeasure.agility:
        final r = score.noteResults;
        if (r.isEmpty) break;
        final clean = r.where((n) => n.centsOff != null && n.centsOff!.abs() <= 50).length;
        final ok = clean / r.length >= 0.75;
        metrics.add(TechMetric('Notas definidas', '$clean de ${r.length}', ok: ok));
        goals.add(ok);
        if (!ok) tips.add('Algunas notas rápidas se borronean: bajá a velocidad "Lento" hasta que todas salgan verdes y después volvé a subir.');
    }
  }

  return TechniqueReport(
    metrics: metrics,
    tips: tips.take(3).toList(),
    notes: notes,
    goalMet: goals.isEmpty ? null : goals.every((g) => g),
  );
}

MelodySegment? _segAt(List<MelodySegment> segs, double t) {
  for (final s in segs) {
    if (t >= s.start - 120 && t <= s.end + 60) return s;
  }
  return null;
}

const _ordinals = ['primera', 'segunda', 'tercera', 'cuarta', 'quinta', 'sexta', 'séptima', 'octava', 'novena', 'décima'];

/// Correcciones nota por nota (solo con lo que se midio): que nota quedo
/// arriba o abajo, cual no se escucho, el ritmo de las ultimas y la
/// comparacion con tu intento anterior. Textos base en espanol con {args}.
List<(String, Map<String, Object?>)> melodyFeedback(List<MelodySegment> segments, ExerciseScore score, {int? previous}) {
  final r = score.noteResults;
  final out = <(String, Map<String, Object?>)>[];
  if (r.isEmpty || r.length != segments.length) return out;
  final byIdx = <int, List<NoteAttemptResult>>{};
  final byRound = <int, List<NoteAttemptResult>>{};
  for (var i = 0; i < r.length; i++) {
    byIdx.putIfAbsent(segments[i].index, () => []).add(r[i]);
    byRound.putIfAbsent(segments[i].round, () => []).add(r[i]);
  }
  final n = byIdx.length;
  String name(int idx) => n == 1 ? 'La nota' : (idx < _ordinals.length ? 'La ${_ordinals[idx]} nota' : 'La nota ${idx + 1}');

  bool heard(NoteAttemptResult x) => x.centsOff != null && x.judgement != NoteJudgement.missed;
  final complete = byRound.values.any((l) => l.every(heard));
  if (complete && n >= 3) out.add(('Completaste las {n} notas del patrón en al menos una vuelta.', {'n': n}));

  final perNote = <(int, double, String, Map<String, Object?>)>[];
  for (final e in byIdx.entries) {
    final cents = [for (final x in e.value) if (heard(x)) x.centsOff!];
    if (cents.length * 2 < e.value.length) {
      perNote.add((e.key, 999, '{nota} casi no se escuchó: cantala más clara y con más presencia.', {'nota': name(e.key)}));
      continue;
    }
    final c = cents.reduce((a, b) => a + b) / cents.length;
    if (c.abs() < 25) continue;
    final light = c.abs() < 45 ? 'ligeramente ' : '';
    perNote.add((
      e.key,
      c.abs(),
      c < 0 ? '{nota} quedó {lig}por debajo de la altura correcta ({c} cents).' : '{nota} quedó {lig}por encima de la altura correcta (+{c} cents).',
      {'nota': name(e.key), 'lig': light, 'c': c.round().abs()},
    ));
  }
  perNote.sort((a, b) => b.$2.compareTo(a.$2));
  for (final p in perNote.take(3)) {
    out.add((p.$3, p.$4));
  }
  if (perNote.isEmpty && n >= 2 && r.where(heard).length >= r.length * 0.8) {
    out.add(('Todas las notas quedaron cerca de su altura (menos de 25 cents en promedio).', {}));
  }

  // Ritmo: entradas tarde o temprano.
  if (n >= 3) {
    double? lag(int idx) {
      final v = [for (final x in byIdx[idx] ?? const <NoteAttemptResult>[]) if (x.timingOffsetMs != null) x.timingOffsetMs!];
      return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
    }

    final a = lag(n - 2), b = lag(n - 1);
    if (a != null && b != null && a.abs() > 140 && b.abs() > 140) {
      out.add(('El ritmo de las últimas dos notas necesita mayor precisión.', {}));
    } else {
      for (var i = 0; i < n; i++) {
        final l = lag(i);
        if (l != null && l.abs() > 180) {
          out.add((l > 0 ? '{nota} entró tarde: anticipala un poco.' : '{nota} entró antes de tiempo.', {'nota': name(i)}));
          break;
        }
      }
    }
  }

  final now = score.overallScore.round();
  if (previous != null) {
    final d = now - previous;
    if (d >= 5) {
      out.add(('Mejoraste tu precisión respecto del intento anterior (+{d} puntos).', {'d': d}));
    } else if (d <= -8) {
      out.add(('Bajó {d} puntos respecto del intento anterior: probá repetirlo más lentamente.', {'d': -d}));
    }
  } else if (now < 55) {
    out.add(('Probá repetir el ejercicio más lentamente.', {}));
  }
  return out;
}
