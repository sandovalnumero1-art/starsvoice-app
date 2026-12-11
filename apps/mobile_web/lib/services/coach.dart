import 'package:core_models/core_models.dart';

import '../l10n/l10n.dart';
import 'exercise_library.dart';
import 'karl_package.dart';

/// Una tecnica que te conviene trabajar ahora, con el por que y el como.
class CoachTip {
  const CoachTip({
    required this.title,
    required this.why,
    required this.how,
    required this.exerciseSlugs,
    this.priority = 1,
  });
  final String title;
  final String why;
  final List<String> how;

  /// Ejercicios de la biblioteca para practicarla (slugs de ExerciseLibrary).
  final List<String> exerciseSlugs;

  /// 3 = urgente, 1 = mantenimiento.
  final int priority;
}

/// Una cancion de la app que te queda bien (y en que tono).
class CoachSongFit {
  const CoachSongFit(this.song, this.shift, this.reason);
  final Song song;

  /// Semitonos para llevarla a tu zona comoda (0 = original).
  final int shift;
  final String reason;
}

/// Una cancion conocida para sumar a la app (generando su .karl).
class CoachSongIdea {
  const CoachSongIdea(this.title, this.artist, this.why);
  final String title;
  final String artist;
  final String why;
}

class CoachPlan {
  const CoachPlan({
    required this.headline,
    required this.diagnosis,
    required this.tips,
    required this.songsInApp,
    required this.songIdeas,
    required this.week,
  });
  final String headline;
  final List<String> diagnosis;
  final List<CoachTip> tips;
  final List<CoachSongFit> songsInApp;
  final List<CoachSongIdea> songIdeas;

  /// Rutina sugerida, dia por dia.
  final List<(String, String)> week;
}

/// Coach personal (sin internet): lee tu tipo de voz, tu rango y tu
/// progreso y arma tecnicas, ejercicios, canciones y una rutina semanal.
class VocalCoach {
  /// Rango tipico (MIDI) de cada tipo de voz y su zona de pasaje.
  static const _typical = {
    VoiceType.bajo: (40, 64, 'Re4–Mi4'),
    VoiceType.baritono: (43, 67, 'Re4–Fa4'),
    VoiceType.tenor: (48, 72, 'Mi4–Sol4'),
    VoiceType.contralto: (53, 77, 'La4–Do5'),
    VoiceType.mezzosoprano: (57, 81, 'Si4–Re5'),
    VoiceType.soprano: (60, 84, 'Do5–Mi5'),
  };

  static CoachPlan build({
    VoiceType? family,
    String? subtype,
    int? tessituraLow,
    int? tessituraHigh,
    int? rangeLow,
    int? rangeHigh,
    double? accuracy,
    double? stability,
    int streakDays = 0,
    int practiceMinutes = 0,
    int sessions = 0,
    List<Song> songs = const [],
  }) {
    final diagnosis = <String>[];
    final tips = <CoachTip>[];

    // --- Diagnostico ---
    if (family == null) {
      diagnosis.add(t('Todavía no sabemos tu tipo de voz: hacé "Descubrí tu voz" para que el plan sea a tu medida.'));
    } else {
      diagnosis.add(t('Tu voz: {voz}.', {'voz': subtype ?? _familyName(family)}));
    }
    final span = rangeLow != null && rangeHigh != null ? rangeHigh - rangeLow : null;
    if (span != null) {
      diagnosis.add(
        t('Rango actual: {a} a {b} ({n} semitonos).', {
          'a': midiToNoteName(rangeLow!),
          'b': midiToNoteName(rangeHigh!),
          'n': span,
        }),
      );
    }
    if (tessituraLow != null && tessituraHigh != null) {
      diagnosis.add(
        t('Donde mejor sonás: {a} a {b}.', {'a': midiToNoteName(tessituraLow), 'b': midiToNoteName(tessituraHigh)}),
      );
    }
    if (sessions > 0 && accuracy != null) {
      diagnosis.add(
        t('Afinación promedio: {a}% · estabilidad: {b}%.', {'a': accuracy.round(), 'b': (stability ?? 0).round()}),
      );
    }

    // --- Tecnicas segun lo que mas te hace falta ---
    tips.add(
      CoachTip(
        title: t('Calentá siempre 5 minutos'),
        why: t('La voz fría se cansa y desafina. Calentar prepara las cuerdas y el aire.'),
        how: [
          t('Humming (boca cerrada, "mmm") en notas cómodas, 1 minuto.'),
          t('Trino de labios ("brrr") subiendo y bajando como una sirena.'),
          t('Tres notas largas suaves en tu zona cómoda.'),
        ],
        exerciseSlugs: const ['larga-0', 'larga-4', 'larga-7'],
      ),
    );
    if (accuracy != null && sessions > 0 && accuracy < 75) {
      tips.add(
        CoachTip(
          title: t('Afinación: escuchar antes de cantar'),
          why: t(
            'Tu afinación promedio es {n}%. La mayoría de las notas se corren por no "pensar" la nota antes de atacarla.',
            {'n': accuracy.round()},
          ),
          how: [
            t('Escuchá la nota del piano, imaginala en tu cabeza y recién ahí cantala.'),
            t('Cantá suave: con poco volumen se corrige mejor.'),
            t('Mirá el rayo: si tu línea queda abajo, subí apenas; si queda arriba, aflojá.'),
          ],
          exerciseSlugs: const ['eco-do-re-mi', 'eco-mi-re-do', 'eco-do-mi-sol', 'eco-sol-mi-do'],
          priority: 3,
        ),
      );
    }
    if (stability != null && sessions > 0 && stability < 70) {
      tips.add(
        CoachTip(
          title: t('Estabilidad: apoyo del aire'),
          why: t('Tu estabilidad es {n}%: la nota tiembla o se cae al final. Es falta de apoyo, no de voz.', {
            'n': stability.round(),
          }),
          how: [
            t('Respiración costal: inspirá 4 tiempos sintiendo que se abren las costillas, soltá en "sss" 8 tiempos.'),
            t('Sostené notas largas pensando en un hilo de aire parejo, sin empujar.'),
            t('Terminá cada nota "arriba": no la dejes caer de golpe.'),
          ],
          exerciseSlugs: const ['larga-0', 'larga-3notas', 'larga-octava'],
          priority: 3,
        ),
      );
    }
    if (family != null && rangeHigh != null) {
      final (typLow, typHigh, passaggio) = _typical[family]!;
      if (rangeHigh < typHigh - 5) {
        tips.add(
          CoachTip(
            title: t('Agudos: voz mixta sin gritar'),
            why: t(
              'Tus agudos llegan a {nota}; una voz como la tuya suele llegar más arriba. Tu zona de pasaje es {pasaje}.',
              {'nota': midiToNoteName(rangeHigh), 'pasaje': passaggio},
            ),
            how: [
              t('Sirenas con "u" o "ng": subí deslizando sin cortar el sonido.'),
              t('En el pasaje, achicá la vocal ("a" → "ə") y bajá el volumen en vez de empujar.'),
              t('Si duele o rasca, pará: los agudos se ganan de a medio tono por semana.'),
            ],
            exerciseSlugs: const ['voc-sirena', 'voc-mixta', 'arp-mayor'],
            priority: 2,
          ),
        );
      }
      if (rangeLow != null && rangeLow > typLow + 5) {
        tips.add(
          CoachTip(
            title: t('Graves: relajar la garganta'),
            why: t('Tus graves llegan a {nota}; con la garganta suelta podés bajar más.', {
              'nota': midiToNoteName(rangeLow),
            }),
            how: [
              t('Bostezá con la boca cerrada: esa sensación de garganta abierta es la de los graves.'),
              t('Bajá por grado conjunto con "o" oscura, sin hundir el mentón.'),
              t('Los graves suenan con poco aire: no los empujes.'),
            ],
            exerciseSlugs: const ['voc-grave', 'esc-mayor-baja'],
            priority: 2,
          ),
        );
      }
    }
    if (span != null && span < 15) {
      tips.add(
        CoachTip(
          title: t('Ampliá tu rango de a poco'),
          why: t('Tu rango es corto todavía. Se agranda con escalas cortas que suben de a medio tono.'),
          how: [
            t('Escala de 5 notas (Do-Re-Mi-Fa-Sol-Fa-Mi-Re-Do) empezando cómoda y subiendo medio tono cada vez.'),
            t('Cuando sientas esfuerzo, volvé a bajar: la idea es estirar, no forzar.'),
          ],
          exerciseSlugs: const ['esc-5-notas', 'esc-mayor-completa'],
          priority: 2,
        ),
      );
    }
    if (streakDays < 3) {
      tips.add(
        CoachTip(
          title: t('Constancia: 10 minutos por día'),
          why: streakDays == 0
              ? t('La voz mejora con práctica corta y diaria, no con sesiones largas cada tanto.')
              : (streakDays == 1
                    ? t('Llevás {n} día seguido: sumá unos más y se nota.', {'n': streakDays})
                    : t('Llevás {n} días seguidos: sumá unos más y se nota.', {'n': streakDays})),
          how: [
            t('Elegí una hora fija (por ejemplo, después de comer).'),
            t('5 minutos de calentamiento + 5 de un ejercicio o una canción.'),
          ],
          exerciseSlugs: const [],
        ),
      );
    }
    tips.sort((a, b) => b.priority.compareTo(a.priority));
    // Solo ejercicios que existen en la biblioteca.
    final known = {for (final e in ExerciseLibrary.all()) e.slug};
    final cleanTips = [
      for (final tip in tips)
        CoachTip(
          title: tip.title,
          why: tip.why,
          how: tip.how,
          priority: tip.priority,
          exerciseSlugs: [
            for (final s in tip.exerciseSlugs)
              if (known.contains(s)) s,
          ],
        ),
    ];

    // --- Canciones de la app que te quedan bien ---
    final center = tessituraLow != null && tessituraHigh != null
        ? (tessituraLow + tessituraHigh) / 2
        : family == null
        ? null
        : (_typical[family]!.$1 + _typical[family]!.$2) / 2 + 2;
    final fits = <CoachSongFit>[];
    if (center != null) {
      for (final song in songs) {
        if (KaraokeSong.of(song) != null) continue;
        final songCenter = (song.lowestNoteMidi + song.highestNoteMidi) / 2;
        final shift = (center - songCenter).round().clamp(-12, 12);
        final songSpan = song.highestNoteMidi - song.lowestNoteMidi;
        final fitsRange = span == null || songSpan <= span;
        final reason = shift == 0
            ? t('Te queda cómoda en el tono original.')
            : t('Cantala en tono {tono} (la app la ajusta sola).', {'tono': '${shift > 0 ? '+' : ''}$shift'});
        fits.add(CoachSongFit(song, shift, fitsRange ? reason : '$reason ${t('Tiene saltos grandes: buen desafío.')}'));
      }
      fits.sort((a, b) => a.song.difficulty.compareTo(b.song.difficulty));
    }

    // --- Rutina semanal ---
    final focus = cleanTips.length > 1 ? cleanTips[1].title : t('Afinación');
    final week = <(String, String)>[
      (t('Lunes'), t('Calentamiento + {foco} (10 min)', {'foco': focus})),
      (t('Martes'), t('Notas largas + una canción de la lista')),
      (t('Miércoles'), t('Escalas subiendo de a medio tono')),
      (t('Jueves'), t('Calentamiento + {foco}', {'foco': focus})),
      (t('Viernes'), t('Karaoke: una canción completa grabando video')),
      (t('Sábado'), t('Repetí el ejercicio que peor te salió en la semana')),
      (t('Domingo'), t('Descanso (o solo humming suave)')),
    ];

    final firstTitle = cleanTips.first.title;
    final headline = cleanTips.first.priority >= 3
        ? t('Esta semana: {tema}', {'tema': appLanguage.value == 'de' ? firstTitle : firstTitle.toLowerCase()})
        : family == null
        ? t('Empecemos por conocer tu voz')
        : t('Vas bien: ahora a crecer en rango y repertorio');

    return CoachPlan(
      headline: headline,
      diagnosis: diagnosis,
      tips: cleanTips,
      songsInApp: fits.take(6).toList(),
      songIdeas: _ideas(family),
      week: week,
    );
  }

  static String _familyName(VoiceType type) => switch (type) {
    VoiceType.bajo => t('Bajo'),
    VoiceType.baritono => t('Barítono'),
    VoiceType.tenor => t('Tenor'),
    VoiceType.contralto => t('Contralto'),
    VoiceType.mezzosoprano => t('Mezzosoprano'),
    VoiceType.soprano => t('Soprano'),
  };

  /// Canciones conocidas que suelen quedar bien en cada tipo de voz.
  static List<CoachSongIdea> _ideas(VoiceType? family) {
    final low = [
      CoachSongIdea('Stand by Me', 'Ben E. King', t('Melodía corta y grave: ideal para afinar con calma.')),
      CoachSongIdea('Sabor a mí', 'Álvaro Carrillo (bolero)', t('Notas largas en zona media-grave: trabaja el apoyo.')),
      CoachSongIdea('Hallelujah', 'Leonard Cohen', t('Rango chico y frases largas: estabilidad y emoción.')),
      CoachSongIdea('Ring of Fire', 'Johnny Cash', t('Graves firmes y ritmo marcado.')),
    ];
    final baritone = [
      CoachSongIdea('Persiana americana', 'Soda Stereo', t('Zona media cómoda para barítono, con ritmo.')),
      CoachSongIdea('Rasguña las piedras', 'Sui Generis', t('Frases largas: control del aire.')),
      CoachSongIdea('Sabor a mí', 'Álvaro Carrillo (bolero)', t('Legato y notas largas en tu zona.')),
      CoachSongIdea('Stand by Me', 'Ben E. King', t('Ideal para afinar y sostener.')),
    ];
    final tenor = [
      CoachSongIdea('Lamento boliviano', 'Enanitos Verdes', t('Zona media-aguda de tenor sin extremos.')),
      CoachSongIdea('De música ligera', 'Soda Stereo', t('Ritmo y agudos medios: perfecta para la mixta.')),
      CoachSongIdea('Yesterday', 'The Beatles', t('Melodía clara: afinación fina.')),
      CoachSongIdea('Perfect', 'Ed Sheeran', t('Llega al pasaje sin forzar: practicá la voz mixta.')),
    ];
    final contralto = [
      CoachSongIdea(
        'Gracias a la vida',
        'Violeta Parra / Mercedes Sosa',
        t('Zona grave-media de contralto, mucho legato.'),
      ),
      CoachSongIdea(
        'Alfonsina y el mar',
        'Ariel Ramírez / Félix Luna',
        t('Frases largas: estabilidad y respiración.'),
      ),
      CoachSongIdea('Valerie', 'Amy Winehouse', t('Ritmo y graves con cuerpo.')),
      CoachSongIdea('Rolling in the Deep', 'Adele', t('Fuerza en zona media; cuidá no gritar el estribillo.')),
    ];
    final mezzo = [
      CoachSongIdea('Hasta la raíz', 'Natalia Lafourcade', t('Zona media cómoda con saltos suaves.')),
      CoachSongIdea('Someone Like You', 'Adele', t('Pasaje al agudo controlado.')),
      CoachSongIdea('Zombie', 'The Cranberries', t('Trabaja el cambio de registro (quiebre controlado).')),
      CoachSongIdea('Jolene', 'Dolly Parton', t('Melodía repetitiva: afinación precisa.')),
    ];
    final soprano = [
      CoachSongIdea('Amor eterno', 'Juan Gabriel (versión Rocío Dúrcal)', t('Agudos con emoción y apoyo.')),
      CoachSongIdea('Hallelujah', 'Leonard Cohen (versión aguda)', t('Rango chico: ideal para pulir afinación.')),
      CoachSongIdea('A Thousand Years', 'Christina Perri', t('Agudos suaves y sostenidos.')),
      CoachSongIdea(
        'My Heart Will Go On',
        'Céline Dion',
        t('Desafío: el final pide mucho apoyo, sin gritar.'),
      ),
    ];
    return switch (family) {
      VoiceType.bajo => low,
      VoiceType.baritono => baritone,
      VoiceType.tenor => tenor,
      VoiceType.contralto => contralto,
      VoiceType.mezzosoprano => mezzo,
      VoiceType.soprano => soprano,
      null => [...baritone.take(2), ...mezzo.take(2)],
    };
  }
}
