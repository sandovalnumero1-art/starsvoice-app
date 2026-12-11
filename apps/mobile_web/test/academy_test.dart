import 'dart:math' as math;

import 'package:audio_engine/audio_engine.dart';
import 'package:core_models/core_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_web/services/exercise_library.dart';
import 'package:mobile_web/services/melody_session.dart';
import 'package:mobile_web/services/singer_references.dart';
import 'package:mobile_web/services/technique_academy.dart';
import 'package:mobile_web/services/technique_analysis.dart';
import 'package:mobile_web/services/voice_profile_store.dart';

/// Voz sintetica a 40 lecturas/s (con la latencia ya sumada).
List<VoicePoint> voice(double from, double to, double Function(double t) midi) => [
  for (var t = from; t <= to; t += 25) (t + voiceLatencyMs, midi(t)),
];

final _emptyScore = PitchExerciseEngine().score(const []);

void main() {
  test('todas las tecnicas tienen 3 niveles y todos sus ejercicios existen', () {
    expect(TechniqueAcademy.techniques.length, greaterThanOrEqualTo(90));
    for (final tech in TechniqueAcademy.techniques) {
      expect(tech.levels.length, 3, reason: tech.id);
      for (var l = 0; l < 3; l++) {
        for (var i = 0; i < tech.levels[l].length; i++) {
          final slug = TechniqueAcademy.slugFor(tech.id, l, i);
          expect(TechniqueAcademy.lookup(slug)?.$1.id, tech.id);
          if (tech.levels[l][i].guided) continue;
          expect(ExerciseLibrary.academyExercise(slug), isNotNull, reason: slug);
          expect(ExerciseLibrary.info(ExerciseLibrary.academyExercise(slug)!)?.focus, tech.name);
        }
      }
    }
    // No ensucian la lista general.
    expect(ExerciseLibrary.all().where((e) => e.slug.startsWith('tec-')), isEmpty);
  });

  test('vibrato: mide velocidad y amplitud de una ondulacion de 6 Hz ±40 cents', () {
    final v = vibratoOf(voice(0, 2500, (t) => 64 + 0.4 * math.sin(2 * math.pi * 6 * t / 1000)))!;
    expect(v.$1, closeTo(6, 0.5));
    expect(v.$2, closeTo(40, 8));
    expect(v.$3, lessThan(0.3));
    final straight = vibratoOf(voice(0, 2500, (t) => 64.02))!;
    expect(straight.$2, lessThan(15));
  });

  test('vibrato: con nota sostenida corta avisa que no alcanza', () {
    final tech = TechniqueAcademy.byId('vibrato')!;
    const seg = MelodySegment(round: 1, index: 0, midi: 64, start: 1000, end: 5000);
    final good = analyzeTechnique(
      tech: tech,
      exercise: tech.levels[0][0],
      segments: [seg],
      raw: voice(1000, 5000, (t) => 64 + 0.35 * math.sin(2 * math.pi * 5.5 * t / 1000)),
      levels: const [],
      score: _emptyScore,
    );
    expect(good.goalMet, isTrue);
    final none = analyzeTechnique(
      tech: tech,
      exercise: tech.levels[0][0],
      segments: [seg],
      raw: voice(1000, 1300, (t) => 64),
      levels: const [],
      score: _emptyScore,
    );
    expect(none.goalMet, isNull);
    expect(none.notes, isNotEmpty);
  });

  test('glissando: distingue deslizar de saltar', () {
    final tech = TechniqueAcademy.byId('glissando')!;
    const segs = [
      MelodySegment(round: 1, index: 0, midi: 60, start: 1000, end: 3000),
      MelodySegment(round: 1, index: 1, midi: 67, start: 3000, end: 5000),
    ];
    double glide(double t) => t < 2700 ? 60 : (t > 3300 ? 67 : 60 + 7 * (t - 2700) / 600);
    double jump(double t) => t < 3000 ? 60 : 67;
    TechniqueReport run(double Function(double) f) => analyzeTechnique(
      tech: tech,
      exercise: tech.levels[0][0],
      segments: segs,
      raw: voice(1000, 5000, f),
      levels: const [],
      score: _emptyScore,
    );
    expect(run(glide).metrics.firstWhere((m) => m.label == 'Deslizamiento').ok, isTrue);
    expect(run(jump).metrics.firstWhere((m) => m.label == 'Deslizamiento').ok, isFalse);
  });

  test('quiebres: detecta saltos bruscos dentro de una nota', () {
    final tech = TechniqueAcademy.byId('mixta')!;
    const segs = [MelodySegment(round: 1, index: 0, midi: 62, start: 1000, end: 4000)];
    final r = analyzeTechnique(
      tech: tech,
      exercise: tech.levels[0][0],
      segments: segs,
      raw: voice(1000, 4000, (t) => (t ~/ 500).isEven ? 62 : 66),
      levels: const [],
      score: _emptyScore,
    );
    expect(r.goalMet, isFalse);
  });

  test('messa di voce: reconoce suave-fuerte-suave', () {
    final tech = TechniqueAcademy.byId('dinamicas')!;
    final ex = tech.levels[2][0];
    const seg = MelodySegment(round: 1, index: 0, midi: 65, start: 1000, end: 7000);
    final levels = <LevelPoint>[
      for (var t = 1000.0; t <= 7000; t += 50) (t, 0.01 + 0.2 * math.sin(math.pi * (t - 1000) / 6000)),
    ];
    final r = analyzeTechnique(
      tech: tech,
      exercise: ex,
      segments: [seg],
      raw: voice(1000, 7000, (t) => 65),
      levels: levels,
      score: _emptyScore,
    );
    expect(r.metrics.firstWhere((m) => m.label == 'Forma del volumen').ok, isTrue);
  });

  test('cantantes similares: un baritono recibe baritonos primero y entre 5 y 10', () {
    const profile = StoredVoiceProfile(
      subtype: 'Barítono lírico',
      family: VoiceType.baritono,
      confidence: 0.8,
      fromSinging: true,
      tessituraLow: 45,
      tessituraHigh: 64,
    );
    final m = similarSingers(profile, {'Jazz'});
    expect(m.length, inInclusiveRange(5, 10));
    expect(m.first.singer.family, VoiceType.baritono);
    expect(m.first.reasons, isNotEmpty);
    // Nunca recomienda voces femeninas a un baritono solo por genero arriba.
    expect(m.take(3).every((x) => [VoiceType.baritono, VoiceType.bajo, VoiceType.tenor].contains(x.singer.family)), isTrue);
  });

  test('combinar artistas arma una rutina que empieza calentando', () {
    final teddy = singers.firstWhere((s) => s.name == 'Teddy Swims');
    final john = singers.firstWhere((s) => s.name == 'John Newman');
    final r = styleTechniques([teddy, john]);
    expect(r.first, 'calentamiento');
    expect(r, contains('fraseo'));
    expect(r.every((id) => TechniqueAcademy.byId(id) != null), isTrue);
  });
}
