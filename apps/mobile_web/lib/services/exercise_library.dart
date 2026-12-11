import 'package:core_models/core_models.dart';

import '../l10n/l10n.dart';
import 'technique_academy.dart';

enum ExerciseLevel { principiante, intermedio, avanzado }

/// Enfoque tecnico, objetivo y pasos de un ejercicio (textos base en
/// espanol; se traducen al mostrarlos con t()).
class ExerciseInfo {
  const ExerciseInfo(this.focus, this.goal, this.steps);
  final String focus;
  final String goal;
  final List<String> steps;
}

/// Biblioteca de ejercicios que trae la app (ademas de los del servidor).
/// Estan escritos en Do (Do4 = 60) y al practicar se transportan solos a la
/// zona comoda de la voz del usuario.
class ExerciseLibrary {
  static const idPrefix = 'lib-';

  static bool isLocal(Exercise exercise) => exercise.id.startsWith(idPrefix);

  static List<Exercise> all() => _all ??= _build();
  static List<Exercise>? _all;

  /// Ejercicios de la academia de tecnicas (no aparecen en la lista general).
  static List<Exercise> academy() => _academy ??= _buildAcademy();
  static List<Exercise>? _academy;

  static Exercise? academyExercise(String slug) {
    for (final e in academy()) {
      if (e.slug == slug) return e;
    }
    return null;
  }

  static List<Exercise> _buildAcademy() {
    final out = <Exercise>[];
    for (final tech in TechniqueAcademy.techniques) {
      for (var l = 0; l < tech.levels.length; l++) {
        for (var i = 0; i < tech.levels[l].length; i++) {
          final ex = tech.levels[l][i];
          if (ex.guided) continue;
          final slug = TechniqueAcademy.slugFor(tech.id, l, i);
          out.add(_exercise(slug, ex.title, ex.kind, const [1, 3, 4][l], ex.steps, ex.ms));
          _info[slug] = ExerciseInfo(tech.name, ex.tip, tech.how);
        }
      }
    }
    return out;
  }

  static Exercise _exercise(String slug, String title, ExerciseKind kind, int difficulty, List<int> steps, int noteMs) =>
      Exercise.fromJson({
        'id': '$idPrefix$slug',
        'slug': slug,
        'title': title,
        'kind': switch (kind) {
          ExerciseKind.sostenerNota => 'sostener_nota',
          ExerciseKind.repetirNotas => 'repetir_notas',
          ExerciseKind.intervalos => 'intervalos',
          ExerciseKind.escalas => 'escalas',
          ExerciseKind.patronMelodico => 'patron_melodico',
          ExerciseKind.arpegios => 'arpegios',
        },
        'difficulty': difficulty,
        'target_pattern': {
          'notes': [for (final s in steps) 60 + s],
          'note_duration_ms': noteMs,
        },
        'created_at': '2026-01-01T00:00:00Z',
      });

  /// Titulo en el idioma actual. Los de la biblioteca se arman con
  /// plantillas traducibles; los del servidor se muestran tal cual.
  static String displayTitle(Exercise exercise) {
    all();
    final parts = _titleParts[exercise.slug];
    if (parts == null) return t(exercise.title);
    final (key, args) = parts;
    return t(key, {for (final e in args.entries) e.key: e.value is String ? t(e.value as String) : e.value});
  }

  static final Map<String, (String, Map<String, Object?>)> _titleParts = {};

  static List<Exercise> _build() {
    final out = <Exercise>[];
    void add(String slug, String title, ExerciseKind kind, int difficulty, List<int> steps, int noteMs) {
      out.add(
        Exercise.fromJson({
          'id': '$idPrefix$slug',
          'slug': slug,
          'title': title,
          'kind': switch (kind) {
            ExerciseKind.sostenerNota => 'sostener_nota',
            ExerciseKind.repetirNotas => 'repetir_notas',
            ExerciseKind.intervalos => 'intervalos',
            ExerciseKind.escalas => 'escalas',
            ExerciseKind.patronMelodico => 'patron_melodico',
            ExerciseKind.arpegios => 'arpegios',
          },
          'difficulty': difficulty,
          'target_pattern': {
            'notes': [for (final s in steps) 60 + s],
            'note_duration_ms': noteMs,
          },
          'created_at': '2026-01-01T00:00:00Z',
        }),
      );
    }

    // --- Notas largas: afinacion y aire sostenidos. ---
    const long = [('Do', 0), ('Re', 2), ('Mi', 4), ('Fa', 5), ('Sol', 7), ('La', 9)];
    for (final (name, step) in long) {
      add('larga-$step', 'Nota larga: $name', ExerciseKind.sostenerNota, 1, [step], 2600);
      _titleParts['larga-$step'] = ('Nota larga: {nota}', {'nota': name});
    }
    add('larga-3notas', 'Tres notas largas', ExerciseKind.sostenerNota, 2, [0, 4, 7], 2400);
    add('larga-octava', 'Nota larga y su octava', ExerciseKind.sostenerNota, 3, [0, 12], 2400);

    // --- Repetir: el piano toca, vos repetis. ---
    const echoes = [
      ('Do-Re-Mi', [0, 2, 4], 1),
      ('Mi-Re-Do', [4, 2, 0], 1),
      ('Do-Mi-Sol', [0, 4, 7], 1),
      ('Sol-Mi-Do', [7, 4, 0], 1),
      ('Ida y vuelta', [0, 2, 0], 1),
      ('Escalón', [0, 2, 4, 2, 0], 2),
      ('Salto y vuelta', [0, 7, 0], 2),
      ('Zigzag', [0, 4, 2, 5, 4, 7], 3),
    ];
    for (final (name, steps, level) in echoes) {
      final slug = 'eco-${name.toLowerCase().replaceAll(' ', '-')}';
      add(slug, 'Repetir: $name', ExerciseKind.repetirNotas, level, steps, 1300);
      _titleParts[slug] = ('Repetir: {nombre}', {'nombre': name});
    }

    // --- Intervalos: todos, subiendo y bajando. ---
    const intervals = [
      ('segunda menor', 1, 2),
      ('segunda mayor', 2, 1),
      ('tercera menor', 3, 2),
      ('tercera mayor', 4, 1),
      ('cuarta justa', 5, 2),
      ('quinta justa', 7, 2),
      ('sexta menor', 8, 4),
      ('sexta mayor', 9, 3),
      ('séptima menor', 10, 4),
      ('séptima mayor', 11, 5),
      ('octava', 12, 3),
    ];
    for (final (name, semis, level) in intervals) {
      add('int-up-$semis', 'Intervalo de $name ↑', ExerciseKind.intervalos, level, [0, semis], 1400);
      add('int-down-$semis', 'Intervalo de $name ↓', ExerciseKind.intervalos, level + (level < 5 ? 1 : 0), [
        semis,
        0,
      ], 1400);
      _titleParts['int-up-$semis'] = ('Intervalo de {nombre} ↑', {'nombre': name});
      _titleParts['int-down-$semis'] = ('Intervalo de {nombre} ↓', {'nombre': name});
    }

    // --- Escalas. ---
    add('esc-5-notas', 'Escala de 5 notas', ExerciseKind.escalas, 1, [0, 2, 4, 5, 7, 5, 4, 2, 0], 900);
    add('esc-mayor-sube', 'Escala mayor subiendo', ExerciseKind.escalas, 2, [0, 2, 4, 5, 7, 9, 11, 12], 900);
    add('esc-mayor-baja', 'Escala mayor bajando', ExerciseKind.escalas, 2, [12, 11, 9, 7, 5, 4, 2, 0], 900);
    add('esc-mayor-completa', 'Escala mayor ida y vuelta', ExerciseKind.escalas, 3, [
      0,
      2,
      4,
      5,
      7,
      9,
      11,
      12,
      11,
      9,
      7,
      5,
      4,
      2,
      0,
    ], 800);
    add('esc-menor', 'Escala menor natural', ExerciseKind.escalas, 3, [0, 2, 3, 5, 7, 8, 10, 12], 900);
    add('esc-menor-armonica', 'Escala menor armónica', ExerciseKind.escalas, 4, [0, 2, 3, 5, 7, 8, 11, 12], 900);
    add('esc-pentatonica', 'Pentatónica mayor', ExerciseKind.escalas, 2, [0, 2, 4, 7, 9, 12], 900);
    add('esc-pentatonica-menor', 'Pentatónica menor (blues)', ExerciseKind.escalas, 3, [0, 3, 5, 7, 10, 12], 900);
    add('esc-cromatica', 'Cromática de 5 notas', ExerciseKind.escalas, 4, [0, 1, 2, 3, 4, 3, 2, 1, 0], 800);
    add('esc-9-notas', 'Escala de 9 notas', ExerciseKind.escalas, 4, [
      0,
      2,
      4,
      5,
      7,
      9,
      11,
      12,
      14,
      12,
      11,
      9,
      7,
      5,
      4,
      2,
      0,
    ], 750);

    // --- Arpegios. ---
    add('arp-mayor', 'Arpegio mayor', ExerciseKind.arpegios, 2, [0, 4, 7, 12, 7, 4, 0], 1000);
    add('arp-menor', 'Arpegio menor', ExerciseKind.arpegios, 2, [0, 3, 7, 12, 7, 3, 0], 1000);
    add('arp-triada', 'Tríada mayor', ExerciseKind.arpegios, 1, [0, 4, 7, 4, 0], 1100);
    add('arp-triada-menor', 'Tríada menor', ExerciseKind.arpegios, 2, [0, 3, 7, 3, 0], 1100);
    add('arp-septima', 'Arpegio de séptima', ExerciseKind.arpegios, 4, [0, 4, 7, 10, 12, 10, 7, 4, 0], 900);
    add('arp-maj7', 'Arpegio maj7', ExerciseKind.arpegios, 4, [0, 4, 7, 11, 12, 11, 7, 4, 0], 900);
    add('arp-disminuido', 'Arpegio disminuido', ExerciseKind.arpegios, 5, [0, 3, 6, 9, 12, 9, 6, 3, 0], 900);
    add('arp-rossini', 'Arpegio Rossini (1-3-5-8-5-3-1)', ExerciseKind.arpegios, 3, [0, 4, 7, 12, 7, 4, 0], 800);

    // --- Vocalizaciones clasicas de calentamiento. ---
    add('voc-123', 'Calentamiento 1-2-3-2-1', ExerciseKind.patronMelodico, 1, [0, 2, 4, 2, 0], 1000);
    add('voc-12345', 'Calentamiento 1-2-3-4-5-4-3-2-1', ExerciseKind.patronMelodico, 1, [
      0,
      2,
      4,
      5,
      7,
      5,
      4,
      2,
      0,
    ], 850);
    add('voc-15', 'Salto 1-5-1', ExerciseKind.patronMelodico, 2, [0, 7, 0], 1200);
    add('voc-54321', 'Bajada 5-4-3-2-1', ExerciseKind.patronMelodico, 1, [7, 5, 4, 2, 0], 1000);
    add('voc-escalera', 'Escalera 1-3-2-4-3-5-4-2-1', ExerciseKind.patronMelodico, 3, [0, 4, 2, 5, 4, 7, 5, 2, 0], 850);
    add('voc-octava-bajada', 'Octava y bajada', ExerciseKind.patronMelodico, 3, [0, 12, 11, 9, 7, 5, 4, 2, 0], 850);
    add('voc-sirena', 'Sirena escalonada', ExerciseKind.patronMelodico, 4, [0, 4, 7, 12, 14, 12, 7, 4, 0], 800);
    add('voc-mixta', 'Voz mixta 1-5-8-5-1', ExerciseKind.patronMelodico, 4, [0, 7, 12, 7, 0], 1100);
    add('voc-agilidad', 'Agilidad rápida', ExerciseKind.patronMelodico, 5, [
      0,
      2,
      4,
      2,
      4,
      5,
      4,
      5,
      7,
      5,
      4,
      2,
      0,
    ], 600);
    add('voc-grave', 'Graves relajados 5-1', ExerciseKind.patronMelodico, 2, [7, 5, 4, 2, 0, -3, -5], 1000);

    // --- Tecnica: cada uno con objetivo y como hacerlo (ver [info]). ---
    void tech(String slug, String title, ExerciseKind kind, int level, List<int> steps, int ms, ExerciseInfo info) {
      add(slug, title, kind, level, steps, ms);
      _info[slug] = info;
    }

    tech(
      'trino-5',
      'Trino de labios 1-2-3-4-5',
      ExerciseKind.patronMelodico,
      1,
      [0, 2, 4, 5, 7, 5, 4, 2, 0],
      900,
      const ExerciseInfo('Calentamiento', 'Despierta la voz sin esfuerzo y equilibra aire y cuerdas.', [
        'Hacé vibrar los labios ("brrr") mientras cantás cada nota.',
        'Si los labios se traban, apoyá los dedos en las mejillas.',
      ]),
    );
    tech(
      'trino-arpegio',
      'Trino de labios en arpegio 1-3-5-8-5-3-1',
      ExerciseKind.arpegios,
      2,
      [0, 4, 7, 12, 7, 4, 0],
      850,
      const ExerciseInfo('Calentamiento', 'Recorre una octava entera sin apretar la garganta.', [
        'Mantené el "brrr" parejo también en la nota aguda.',
        'Dejá que el aire haga el trabajo; no empujes con el cuello.',
      ]),
    );
    tech(
      'boca-cerrada',
      'Boca cerrada "mmm" 5-4-3-2-1',
      ExerciseKind.patronMelodico,
      1,
      [7, 5, 4, 2, 0],
      1000,
      const ExerciseInfo('Resonancia', 'Lleva el sonido hacia adelante, a la máscara.', [
        'Labios cerrados, dientes separados y lengua relajada.',
        'Buscá un cosquilleo en los labios y la nariz.',
      ]),
    );
    tech(
      'vocales-una-nota',
      'Vocales i-e-a-o-u en una nota',
      ExerciseKind.sostenerNota,
      1,
      [0, 0, 0, 0, 0],
      1400,
      const ExerciseInfo('Vocales', 'Mantiene la afinación aunque cambie la vocal.', [
        'Cantá una vocal por nota: i, e, a, o, u.',
        'Cambiá solo la boca y la lengua; la nota no se mueve.',
      ]),
    );
    tech(
      'vocales-escala',
      'Vocales subiendo i-e-a-o-u',
      ExerciseKind.escalas,
      2,
      [0, 2, 4, 5, 7],
      1100,
      const ExerciseInfo('Vocales', 'Vocales parejas y claras mientras subís.', [
        'Una vocal por nota: i, e, a, o, u.',
        'Que todas suenen con el mismo brillo y volumen.',
      ]),
    );
    tech(
      'apoyo-larga',
      'Respiración: nota larga con apoyo',
      ExerciseKind.sostenerNota,
      1,
      [4],
      4500,
      const ExerciseInfo('Respiración', 'Sostiene el aire de forma pareja de principio a fin.', [
        'Inspirá por la nariz expandiendo costillas y panza, sin subir los hombros.',
        'Sostené la nota en "u" con el volumen estable hasta el final.',
      ]),
    );
    tech(
      'intervalo-4-5',
      'Cuarta y quinta 1-4-1-5-1',
      ExerciseKind.intervalos,
      2,
      [0, 5, 0, 7, 0],
      1200,
      const ExerciseInfo('Afinación', 'Entrena el oído para los saltos más comunes.', [
        'Escuchá cada salto y cantalo sin deslizar.',
        'Volvé siempre a la misma nota base, bien afinada.',
      ]),
    );
    tech(
      'caida-cabeza',
      'Caída en "u" 8-5-3-1',
      ExerciseKind.arpegios,
      2,
      [12, 7, 4, 0],
      1100,
      const ExerciseInfo('Mezcla', 'Baja de la voz de cabeza a la de pecho sin cortes.', [
        'Empezá arriba con una "u" liviana y aireada.',
        'Al bajar, dejá que la voz gane cuerpo de a poco.',
      ]),
    );
    tech(
      'staccato-arpegio',
      'Staccato "ja" 1-3-5-8-5-3-1',
      ExerciseKind.arpegios,
      3,
      [0, 4, 7, 12, 7, 4, 0],
      450,
      const ExerciseInfo('Articulación', 'Activa el apoyo con ataques cortos y limpios.', [
        'Notas cortas y separadas con "ja", como una risa.',
        'Sentí que la panza se mueve hacia adentro en cada nota.',
      ]),
    );
    tech(
      'octava-arpegio',
      'Octava y arpegio 1-8-5-3-1',
      ExerciseKind.arpegios,
      3,
      [0, 12, 7, 4, 0],
      1000,
      const ExerciseInfo('Extensión', 'Salta a la octava sin tensión y baja con control.', [
        'Pensá la nota aguda antes de cantarla y dejala liviana.',
        'Bajá por el arpegio sin aflojar el apoyo.',
      ]),
    );
    tech(
      'mezcla-gug',
      'Voz mixta con "gug" 1-3-5-8-5-3-1',
      ExerciseKind.arpegios,
      3,
      [0, 4, 7, 12, 7, 4, 0],
      900,
      const ExerciseInfo('Mezcla', 'Cruza el passaggio sin quiebres ni gritos.', [
        'Cantá "gug" corto, sin subir la laringe.',
        'En la nota aguda pensá en una voz más chica, no más fuerte.',
      ]),
    );
    tech(
      'messa-di-voce',
      'Messa di voce: crecer y apagar',
      ExerciseKind.sostenerNota,
      4,
      [7],
      5000,
      const ExerciseInfo('Respiración', 'Controla el volumen sin que se mueva la afinación.', [
        'Empezá suave, crecé hasta forte y volvé a piano en la misma nota.',
        'La afinación queda quieta mientras cambia el volumen.',
      ]),
    );
    tech(
      'sirena-amplia',
      'Sirena amplia con "ng"',
      ExerciseKind.patronMelodico,
      4,
      [0, 7, 12, 16, 12, 7, 0],
      800,
      const ExerciseInfo('Extensión', 'Une graves y agudos sin cortes ni quiebres.', [
        'Cantá "ng" (como al final de "ring") y deslizá entre las notas sin cortar.',
        'Si aparece un quiebre, bajá el volumen en vez de forzar.',
      ]),
    );
    tech(
      'melisma-rapido',
      'Melisma rápido 1-2-3-4-5-4-3-2-1',
      ExerciseKind.patronMelodico,
      4,
      [0, 2, 4, 5, 7, 5, 4, 2, 0],
      420,
      const ExerciseInfo('Agilidad', 'Notas rápidas y definidas, sin borronear.', [
        'Cantá en "a" con la voz liviana, sin meter una "h" entre notas.',
        'Si se borronea, achicá el volumen, no la precisión.',
      ]),
    );
    tech(
      'riff-pentatonico',
      'Riff pentatónico bajando',
      ExerciseKind.patronMelodico,
      5,
      [12, 9, 7, 4, 2, 0],
      380,
      const ExerciseInfo('Agilidad', 'El adorno típico del pop y el soul, limpio y afinado.', [
        'Bajá ligado y rápido en "a".',
        'Cada nota tiene que sonar, aunque sea breve.',
      ]),
    );
    tech(
      'mezcla-nei-amplio',
      'Voz mixta "nei" en octava y media',
      ExerciseKind.arpegios,
      5,
      [0, 4, 7, 12, 16, 19, 16, 12, 7, 4, 0],
      800,
      const ExerciseInfo('Mezcla', 'Lleva la voz mixta hasta tus agudos con brillo.', [
        'Usá "nei" con un sonido brillante y algo nasal, como un quejido.',
        'Si aprieta, volvé al "gug" o bajá un tono.',
      ]),
    );

    return out;
  }

  static final Map<String, ExerciseInfo> _info = {};

  /// Los ejercicios sin instrucciones propias usan las de su tipo.
  static const _defaultInfo = {
    ExerciseKind.sostenerNota: ExerciseInfo('Respiración', 'Sostiene la nota afinada y pareja de principio a fin.', [
      'Inspirá por la nariz sin subir los hombros y cantá en "a" o "u".',
      'Mantené el volumen parejo: si la nota tiembla, bajá un poco el volumen.',
    ]),
    ExerciseKind.repetirNotas: ExerciseInfo('Afinación', 'Repetí lo que toca el piano, nota por nota, sin deslizar.', [
      'Escuchá la nota completa antes de cantarla.',
      'Entrá apenas termina el piano, con la nota ya pensada.',
    ]),
    ExerciseKind.intervalos: ExerciseInfo('Afinación', 'Entrena el oído para saltar a la nota justa.', [
      'Cantá las dos notas limpias, sin pasar por las del medio.',
      'Imaginá la segunda nota antes de cantarla.',
    ]),
    ExerciseKind.escalas: ExerciseInfo('Agilidad', 'Notas parejas y afinadas subiendo y bajando.', [
      'Cantá ligado en "a", con el mismo volumen en todas las notas.',
      'Si una nota se desafina, repetí la escala más lento.',
    ]),
    ExerciseKind.patronMelodico: ExerciseInfo('Calentamiento', 'Suelta la voz y conecta las notas sin esfuerzo.', [
      'Mantené la garganta relajada y el aire constante.',
      'Pensá la melodía entera antes de empezar.',
    ]),
    ExerciseKind.arpegios: ExerciseInfo('Extensión', 'Saltos limpios entre las notas del acorde.', [
      'Apoyá el aire antes de cada salto para no "gritar" la nota aguda.',
      'Bajá con control: las notas de vuelta también cuentan.',
    ]),
  };

  /// Objetivo e instrucciones del ejercicio.
  static ExerciseInfo? info(Exercise exercise) {
    all();
    academy();
    return _info[exercise.slug] ?? _defaultInfo[exercise.kind];
  }

  static int _dayIndex([DateTime? day]) {
    final d = day ?? DateTime.now();
    return d.year * 400 + d.month * 31 + d.day;
  }

  static bool _fits(Exercise e, ExerciseLevel? level) => level == null ? e.difficulty <= 2 : levelOf(e) == level;

  /// Ejercicio del dia: cambia cada dia, del nivel de la persona (o entre
  /// los faciles si no lo sabemos).
  static Exercise? todayPick(List<Exercise> exercises, ExerciseLevel? level, [DateTime? day]) {
    var pool = exercises.where((e) => _fits(e, level)).toList();
    if (pool.isEmpty) pool = exercises;
    return pool.isEmpty ? null : pool[_dayIndex(day) % pool.length];
  }

  /// Rutina del dia: calentar, aire, afinar, extender y agilidad, en ese
  /// orden, con ejercicios del nivel de la persona que rotan cada dia.
  static List<Exercise> routine(ExerciseLevel? level, [DateTime? day]) {
    final lib = all();
    final l = level ?? ExerciseLevel.principiante;
    final plan = <(List<String>, ExerciseKind)>[
      (['trino-5', 'boca-cerrada', 'trino-arpegio'], ExerciseKind.patronMelodico),
      (['apoyo-larga', 'larga-4', 'messa-di-voce'], ExerciseKind.sostenerNota),
      (['intervalo-4-5'], ExerciseKind.intervalos),
      (['caida-cabeza', 'octava-arpegio', 'mezcla-gug'], ExerciseKind.arpegios),
      (['esc-5-notas', 'melisma-rapido', 'voc-agilidad'], ExerciseKind.escalas),
    ];
    final out = <Exercise>[];
    final seed = _dayIndex(day);
    for (var i = 0; i < plan.length; i++) {
      final (fixed, kind) = plan[i];
      final candidates = [
        for (final s in fixed) lib.firstWhere((e) => e.slug == s),
        ...lib.where((e) => e.kind == kind),
      ].where((e) => levelOf(e) == l && !out.contains(e)).toList();
      if (candidates.isEmpty) continue;
      out.add(candidates[(seed + i * 7) % candidates.length]);
    }
    return out;
  }

  /// Nivel segun la dificultad 1-5.
  static ExerciseLevel levelOf(Exercise exercise) => exercise.difficulty <= 2
      ? ExerciseLevel.principiante
      : (exercise.difficulty == 3 ? ExerciseLevel.intermedio : ExerciseLevel.avanzado);

  static String levelLabel(ExerciseLevel level) => switch (level) {
    ExerciseLevel.principiante => t('Principiante'),
    ExerciseLevel.intermedio => t('Intermedio'),
    ExerciseLevel.avanzado => t('Avanzado'),
  };

  /// Segundos aproximados que lleva el ejercicio (escuchar + cantar).
  static int estimatedSeconds(Exercise exercise) {
    final notes = (exercise.targetPattern['notes'] as List).length;
    final ms = (exercise.targetPattern['note_duration_ms'] as int?) ?? 2000;
    return (notes * (ms + 1800) / 1000).round();
  }
}
