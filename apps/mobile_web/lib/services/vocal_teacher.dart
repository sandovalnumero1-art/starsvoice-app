import '../l10n/l10n.dart';
import 'academy_log.dart';
import 'technique_academy.dart';
import 'technique_progress_store.dart';
import 'voice_profile_store.dart';

/// Respuesta del profesor: texto y tecnicas para practicar desde ahi.
class TeacherReply {
  const TeacherReply(this.text, {this.techIds = const [], this.openRoutines = false, this.openEar = false});
  final String text;
  final List<String> techIds;
  final bool openRoutines;
  final bool openEar;
}

/// Profesor vocal: responde con la guia pedagogica de la academia y con tus
/// resultados medidos. Funciona sin conexion; no diagnostica ni adivina lo
/// que pasa dentro del cuerpo.
class VocalTeacher {
  static const suggestions = [
    '¿Cómo hago un melisma?',
    '¿Cómo puedo mejorar mi vibrato?',
    '¿Por qué no alcanzo esta nota?',
    '¿Qué ejercicio me conviene practicar?',
    '¿Cómo puedo mejorar mi afinación?',
    '¿Cómo respiro para cantar?',
  ];

  /// Palabras clave → tecnica (sin tildes, en minuscula).
  static const _keywords = <(String, String)>[
    ('melisma', 'melisma'),
    ('riff', 'riffs'),
    ('run', 'runs'),
    ('vibrato', 'vibrato'),
    ('belt', 'belting'),
    ('falsete', 'falsete'),
    ('mixta', 'mixta'),
    ('voz de cabeza', 'cabeza'),
    ('cabeza', 'cabeza'),
    ('voz de pecho', 'pecho'),
    ('pecho', 'pecho'),
    ('passaggio', 'pasaje'),
    ('pasaje', 'pasaje'),
    ('quiebr', 'transiciones'),
    ('registro', 'transiciones'),
    ('respir', 'resp_costo'),
    ('aire', 'resp_exhalacion'),
    ('apoyo', 'resp_aire_voz'),
    ('postura', 'resp_postura'),
    ('gliss', 'glissando'),
    ('portamento', 'portamento'),
    ('sirena', 'sirenas'),
    ('legato', 'legato_puro'),
    ('ligad', 'legato_puro'),
    ('staccato', 'staccato'),
    ('twang', 'twang'),
    ('rasp', 'raspada'),
    ('distors', 'distorsion'),
    ('fry', 'vocal_fry'),
    ('resonan', 'resonancia'),
    ('timbre', 'timbre'),
    ('diccion', 'diccion'),
    ('pronunci', 'diccion'),
    ('lengua', 'lengua'),
    ('mandibula', 'mandibula'),
    ('labio', 'labios'),
    ('vocal', 'trans_vocalicas'),
    ('escala menor', 'escalas_menores'),
    ('escala', 'escalas_mayores'),
    ('intervalo', 'intervalos'),
    ('arpegio', 'arpegios'),
    ('pentaton', 'pentatonicas'),
    ('armon', 'armonia_terceras'),
    ('segunda voz', 'armonia_terceras'),
    ('microfono', 'microfono'),
    ('volumen', 'intensidades'),
    ('dinamica', 'dinamicas'),
    ('messa', 'messa_di_voce'),
    ('crescendo', 'crescendo'),
    ('improvis', 'improvisacion'),
    ('agilidad', 'agilidad'),
    ('rapid', 'agilidad'),
    ('fraseo', 'fraseo'),
    ('frase', 'resp_fraseo'),
    ('calent', 'calentamiento'),
    ('trino', 'trino_labios'),
    ('humming', 'humming'),
    ('jazz', 'jazz'),
    ('soul', 'soul'),
    ('gospel', 'gospel'),
    ('rock', 'rock'),
    ('r&b', 'rnb'),
    ('rnb', 'rnb'),
    ('pop', 'pop'),
    ('balada', 'baladas'),
    ('clasic', 'clasico'),
    ('lirico', 'clasico'),
    ('folclor', 'folclore'),
    ('mordente', 'mordentes'),
    ('grupet', 'grupetos'),
    ('apoyatura', 'apoyaturas'),
    ('ornament', 'ornamentos'),
    ('solfeo', 'solfeo'),
  ];

  static String _norm(String s) {
    const from = 'áéíóúüñÁÉÍÓÚÜÑ';
    const to = 'aeiouunAEIOUUN';
    final b = StringBuffer();
    for (final c in s.split('')) {
      final i = from.indexOf(c);
      b.write(i < 0 ? c : to[i]);
    }
    return b.toString().toLowerCase();
  }

  static bool _has(String q, List<String> words) => words.any(q.contains);

  static Future<TeacherReply> answer(String question) async {
    final q = _norm(question);
    final progress = await TechniqueProgressStore.load();
    final profile = await VoiceProfileStore.load();

    // 1. Seguridad primero.
    if (_has(q, ['dolor', 'duele', 'ardor', ' arde', 'ronquera', 'ronca', 'afon', 'molestia', 'lastim', 'sangr', 'perdi la voz', 'me quede sin voz', 'picazon'])) {
      return TeacherReply(
        t('Si sentís dolor, ardor, ronquera, picazón o perdiste la voz: pará de cantar ahora y descansá la voz (hablá poco, tomá agua). '
            'No sigas practicando para "atravesar" la molestia. Si persiste más de unos días, o aparece sin motivo, consultá a un médico '
            'otorrinolaringólogo o a un fonoaudiólogo. Yo no puedo diagnosticar nada con el micrófono.'),
      );
    }
    if (_has(q, ['nodulo', 'polipo', 'lesion', 'quiste', 'diagnost', 'enfermedad', 'medico'])) {
      return TeacherReply(
        t('No puedo diagnosticar lesiones ni el estado de tus pliegues vocales: el micrófono solo escucha el sonido. '
            'Ante cualquier duda de salud vocal, consultá a un otorrinolaringólogo o a un fonoaudiólogo. Los ejercicios de la academia no son un tratamiento.'),
      );
    }

    // 2. Que practicar.
    if (_has(q, ['que practico', 'que me conviene', 'por donde empiezo', 'que hago hoy', 'que ejercicio', 'recomend', 'rutina', 'entrenamiento'])) {
      final next = await TechniqueProgressStore.suggestedTechniques();
      final weak = await AcademyLog.weakest();
      final b = StringBuffer();
      if (weak != null && weak.$2 < 80) {
        b.write(t('Lo que más te está costando es {x} (último {n}%). ', {'x': t(weak.$1.name), 'n': weak.$2}));
      } else if (progress.isEmpty) {
        b.write(t('Todavía no tengo resultados tuyos. '));
      }
      b.write(t('Te propongo esta sesión: {l}. Cada ejercicio va en tu tono y en tu nivel. También podés armar una rutina de 10 a 60 minutos con un objetivo.', {
        'l': next.map((id) => t(TechniqueAcademy.byId(id)!.name)).join(', '),
      }));
      return TeacherReply(b.toString(), techIds: next, openRoutines: true);
    }

    // 3. Rango: notas que no salen.
    final high = _has(q, ['agud', 'alta', 'alto', 'no alcanzo', 'no llego', 'subir']);
    final low = _has(q, ['grave', 'baja', 'bajo', 'bajar']);
    if (_has(q, ['no alcanzo', 'no llego', 'no me sale la nota', 'esta nota', 'notas altas', 'notas agudas', 'notas graves', 'agudos', 'graves']) || (high && q.contains('nota'))) {
      final lo = profile?.tessituraLow, hi = profile?.tessituraHigh;
      final range = lo != null && hi != null
          ? t('Según tus pruebas, tu zona cómoda va de {a} a {b}. ', {'a': noteWithOctave(lo), 'b': noteWithOctave(hi)})
          : t('Hacé la prueba de rango en "Descubrí tu voz" para que sepa tu zona cómoda. ');
      final text = low && !high
          ? '$range${t('Las notas graves salen con la voz relajada y sin empujar la laringe hacia abajo: probá voz de pecho y vocalizaciones bajando de a poco. No fuerces notas fuera de tu rango: la academia transporta los ejercicios a tu tesitura.')}'
          : '$range${t('Para los agudos: más liviano, no más fuerte. Usá vocales cerradas ("u", "i"), sirenas en "ng" y voz de cabeza o mixta. Si una nota no sale cómoda, todavía no es para hoy: la academia transporta los ejercicios a tu tesitura y el rango se amplía de a poco, sin forzar.')}';
      return TeacherReply(text, techIds: low && !high ? const ['pecho', 'vocalizaciones'] : const ['sirenas', 'cabeza', 'mixta', 'pasaje']);
    }

    // 4. Afinacion con datos.
    if (_has(q, ['afin', 'desafin', 'desentono', 'entonar', 'entono'])) {
      final log = await AcademyLog.load();
      final p = [for (final e in log.reversed.take(10)) if (e.pitch != null) e.pitch!];
      final data = p.isEmpty
          ? t('Todavía no tengo mediciones de tu afinación. ')
          : t('Tu afinación medida en los últimos ejercicios es de {n}% en promedio. ', {'n': (p.reduce((a, b) => a + b) / p.length).round()});
      return TeacherReply(
        '$data${t('Para mejorarla: escuchá la nota completa antes de cantar, imaginá el sonido y usá la pista en vivo (si te marca abajo, pensá la nota más arriba). Practicá imitación de notas, intervalos y el entrenamiento auditivo; al subir, cuidá no quedar abajo.')}',
        techIds: const ['imitacion', 'afinacion', 'intervalos'],
        openEar: true,
      );
    }

    // 5. Tipo de voz.
    if (_has(q, ['tipo de voz', 'que voz tengo', 'soy tenor', 'soy baritono', 'soy bajo', 'soy soprano', 'tesitura', 'clasific'])) {
      if (profile == null) {
        return TeacherReply(t('Hacé la prueba de "Descubrí tu voz" (mejor la cantada). La clasificación es orientativa y no definitiva con una sola prueba: lo importante es entrenar en tu rango cómodo real.'));
      }
      final tess = profile.tessituraLow != null && profile.tessituraHigh != null
          ? t(' Tu zona cómoda: {a} a {b}.', {'a': noteWithOctave(profile.tessituraLow!), 'b': noteWithOctave(profile.tessituraHigh!)})
          : '';
      return TeacherReply(
        t('Según tus pruebas, tu voz es {x}.{tess} Es una clasificación orientativa: puede cambiar con más pruebas y con el entrenamiento. Los ejercicios se adaptan a tu rango cómodo real, no a la etiqueta.', {
          'x': t(profile.subtype),
          'tess': tess,
        }),
      );
    }

    // 6. 3D.
    if (_has(q, ['3d', 'anatom', 'diafragma', 'cuerdas vocales', 'pliegues', 'laringe'])) {
      return TeacherReply(
        t('El laboratorio anatómico 3D (modelos de hombre y mujer, con pulmones, diafragma, laringe, pliegues vocales, lengua y más) está preparado y llegará más adelante. '
            'Importante: la app no puede medir tu diafragma, tu lengua ni tus pliegues con el micrófono; las animaciones serán educativas.'),
      );
    }

    // 7. Una tecnica concreta.
    for (final (k, id) in _keywords) {
      if (!q.contains(k)) continue;
      final tech = TechniqueAcademy.byId(id);
      if (tech == null) continue;
      return TeacherReply(await _explain(tech, progress[id]), techIds: [id]);
    }

    if (_has(q, ['hola', 'buenas', 'que tal', 'quien sos', 'que podes'])) {
      return TeacherReply(
        t('¡Hola! Soy tu profesor vocal. Preguntame cómo hacer cualquier técnica (melismas, vibrato, belting, respiración…), qué practicar hoy, '
            'por qué no te sale una nota o cómo mejorar tu afinación. Respondo con la guía de la academia y con tus resultados medidos.'),
      );
    }

    return TeacherReply(
      t('No tengo una respuesta precisa para eso. Probá preguntarme por una técnica (por ejemplo "¿cómo hago un run?"), por tu afinación, '
          'por notas que no te salen o qué practicar hoy.'),
    );
  }

  static Future<String> _explain(Technique tech, TechProgress? p) async {
    final b = StringBuffer()
      ..write('${t(tech.name)}: ${t(tech.summary)}\n\n')
      ..write('${t('Cómo hacerlo')}:\n');
    for (final h in tech.how) {
      b.write('→ ${t(h)}\n');
    }
    if (tech.id.startsWith('vib') || tech.id == 'tono_recto') {
      b.write('\n${t('No lo fuerces sacudiendo la mandíbula ni el abdomen: el vibrato natural aparece cuando la voz está libre. Que no aparezca no es un defecto.')}\n');
    }
    if (tech.notMeasured != null) b.write('\n${t(tech.notMeasured!)}\n');
    if (p != null && p.last != null) {
      b.write('\n${t('Tus datos: nivel {nivel}, último {n}%, mejor {b}%.', {'nivel': t(levelNames[p.level]), 'n': p.last, 'b': p.best})}');
      if (p.last! < 55) {
        b.write(' ${t('Te viene costando: bajá la velocidad a "Lento" y practicá el nivel anterior.')}');
      } else if (p.last! >= 82) {
        b.write(' ${t('¡Vas muy bien! Una práctica más así y subís de nivel.')}');
      }
    } else {
      b.write('\n${t('Todavía no la practicaste: empezá por el nivel principiante.')}');
    }
    if (tech.safety != null) b.write('\n\n⚠️ ${t(tech.safety!)}');
    return b.toString();
  }
}
