import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Pregunta para comprobar lo aprendido.
class CourseQuiz {
  const CourseQuiz(this.question, this.options, this.correct, this.why);
  final String question;
  final List<String> options;
  final int correct;

  /// Por que esa es la respuesta.
  final String why;
}

/// Una leccion: aprender (texto), practicar (tecnicas de la academia o
/// entrenamiento auditivo) y comprobar (pregunta).
class CourseLesson {
  const CourseLesson({
    required this.id,
    required this.title,
    required this.minutes,
    required this.theory,
    required this.keys,
    required this.mistakes,
    required this.quiz,
    this.practice = const [],
    this.ear = false,
  });
  final String id;
  final String title;
  final int minutes;
  final List<String> theory;
  final List<String> keys;
  final List<String> mistakes;
  final CourseQuiz quiz;

  /// Tecnicas de la academia para practicar (la primera es la principal).
  final List<String> practice;

  /// Practica en el entrenamiento auditivo.
  final bool ear;
}

class CourseModule {
  const CourseModule(this.id, this.title, this.glyph, this.goal, this.lessons);
  final String id;
  final String title;
  final String glyph;
  final String goal;
  final List<CourseLesson> lessons;
}

typedef _L = CourseLesson;
typedef _Q = CourseQuiz;

/// Curso "Aprendé a cantar desde cero": 8 modulos, 40 lecciones en orden.
const singingCourse = <CourseModule>[
  CourseModule('voz', 'Conocé tu instrumento', 'resonancia', 'Entender cómo funciona la voz y prepararla para cantar.', [
    _L(
      id: 'voz-1',
      title: 'Cómo funciona la voz',
      minutes: 4,
      theory: [
        'La voz necesita tres cosas: aire (los pulmones), algo que vibre (los pliegues vocales, en la laringe) y espacios que amplifiquen y den color al sonido (garganta, boca y nariz).',
        'Cuando el aire pasa entre los pliegues vocales, estos vibran muy rápido: esa vibración es la nota. Cuanto más rápido vibran, más aguda es la nota.',
        'La boca, la lengua y los labios cambian la forma de ese espacio y así se forman las vocales y el timbre de tu voz.',
      ],
      keys: ['Aire + vibración + resonancia = voz.', 'La altura de la nota depende de la vibración de los pliegues.', 'La boca y la lengua forman las vocales y el color.'],
      mistakes: ['Pensar que cantar es "hacer fuerza con la garganta".', 'Creer que la voz se tiene o no se tiene: se entrena.'],
      quiz: _Q('¿Qué produce la nota que cantás?', ['La lengua', 'La vibración de los pliegues vocales', 'Los pulmones solos'], 1,
          'El aire hace vibrar los pliegues vocales; esa vibración es la nota. La boca y la lengua le dan forma y color.'),
      practice: ['humming'],
    ),
    _L(
      id: 'voz-2',
      title: 'Postura para cantar',
      minutes: 4,
      theory: [
        'Una buena postura no es rígida: es cómoda y libre. Pies al ancho de la cadera, rodillas sueltas, hombros caídos y cabeza alineada, sin levantar el mentón.',
        'Si el cuello o los hombros están tensos, la laringe también se tensa y la voz sale más apretada.',
      ],
      keys: ['Cómoda, no rígida.', 'Hombros abajo y sueltos.', 'Mentón paralelo al piso.'],
      mistakes: ['Levantar el mentón para llegar a los agudos.', 'Pararse "duro" como un soldado.'],
      quiz: _Q('Para un agudo conviene…', ['Levantar el mentón', 'Mantener la cabeza alineada y el cuello libre', 'Tensar los hombros'], 1,
          'Levantar el mentón estira y tensa el cuello. Con la cabeza alineada la laringe trabaja libre.'),
      practice: ['resp_postura'],
    ),
    _L(
      id: 'voz-3',
      title: 'Respirar para cantar',
      minutes: 5,
      theory: [
        'Para cantar se respira hacia abajo y hacia los costados: las costillas se abren y la zona del abdomen se expande, sin subir los hombros.',
        'Lo más importante no es cuánto aire entra sino cómo lo soltás: de forma pareja y controlada, como si llenaras un globo despacio.',
      ],
      keys: ['Costillas y abdomen se expanden.', 'Los hombros no suben.', 'Soltar el aire parejo es la clave.'],
      mistakes: ['Respirar subiendo los hombros (respiración alta).', 'Tomar muchísimo aire y soltarlo de golpe.'],
      quiz: _Q('Al inspirar para cantar, los hombros…', ['Suben', 'Quedan quietos y relajados', 'Van hacia adelante'], 1,
          'Si suben los hombros, la respiración es alta y tensa. Las costillas y el abdomen son los que se expanden.'),
      practice: ['resp_costo', 'resp_exhalacion'],
    ),
    _L(
      id: 'voz-4',
      title: 'Calentar la voz',
      minutes: 5,
      theory: [
        'Como cualquier músculo, la voz rinde mejor y se cuida más si la calentás. Empezá con sonidos suaves que no exijan: trinos de labios, "mmm" y sirenas cortas.',
        'Calentá en tu zona cómoda y subí de a poco. Unos 5 minutos alcanzan para empezar.',
      ],
      keys: ['Siempre calentar antes de cantar.', 'Empezar suave y en la zona cómoda.', 'Trinos y "mmm" son ideales.'],
      mistakes: ['Empezar directo con agudos fuertes.', 'Calentar gritando.'],
      quiz: _Q('¿Con qué conviene empezar a calentar?', ['Un agudo fuerte', 'Trinos de labios y "mmm" suaves', 'Cantar la canción más difícil'], 1,
          'Los trinos y el "mmm" equilibran aire y voz con muy poco esfuerzo.'),
      practice: ['trino_labios', 'calentamiento'],
    ),
    _L(
      id: 'voz-5',
      title: 'Cuidar tu voz',
      minutes: 3,
      theory: [
        'Hidratate (agua durante el día), dormí bien y evitá gritar o carraspear seguido. Si la voz está cansada, descansala.',
        'Cantar no debe doler. Si sentís dolor, ardor, picazón o ronquera, pará. Si dura varios días, consultá a un otorrinolaringólogo o fonoaudiólogo.',
      ],
      keys: ['Agua y descanso.', 'Cantar no duele: si duele, parás.', 'Ronquera que no se va = consulta profesional.'],
      mistakes: ['Seguir cantando con dolor "para acostumbrarse".', 'Carraspear todo el tiempo.'],
      quiz: _Q('Si te duele la garganta al cantar…', ['Seguís para que se acostumbre', 'Parás y descansás la voz', 'Cantás más fuerte'], 1,
          'El dolor es una señal de que algo no está bien. Parar y descansar es lo correcto.'),
      practice: ['vocalizaciones'],
    ),
  ]),
  CourseModule('afinacion', 'Afinar', 'afinacion', 'Escuchar una nota y cantarla justa.', [
    _L(
      id: 'af-1',
      title: 'Escuchar antes de cantar',
      minutes: 4,
      theory: [
        'Afinar es, primero, escuchar. Antes de cantar una nota, escuchala completa e imaginala en tu cabeza.',
        'La app te muestra en vivo tu voz y la nota objetivo: si tu línea está abajo, pensá la nota más arriba, y al revés.',
      ],
      keys: ['Escuchar e imaginar la nota.', 'Usar la pista en vivo para corregir.', 'Corregir de a poco, sin deslizar.'],
      mistakes: ['Empezar a cantar antes de escuchar la nota entera.', 'Buscar la nota deslizando desde abajo.'],
      quiz: _Q('Si la pista te muestra abajo de la nota…', ['Pensá la nota más arriba', 'Cantá más fuerte', 'Bajá más'], 0,
          'Estar "bajo" es estar por debajo de la altura: hay que pensar la nota un poco más arriba.'),
      practice: ['imitacion'],
      ear: true,
    ),
    _L(
      id: 'af-2',
      title: 'Notas largas y estables',
      minutes: 4,
      theory: [
        'Sostener una nota sin que se mueva entrena el control del aire y el oído. Empezá suave, justo en la nota, y terminala sin que se caiga.',
      ],
      keys: ['Inicio justo, sin deslizar.', 'Aire parejo.', 'El final no se cae.'],
      mistakes: ['Que la nota baje al final por falta de aire.', 'Empezar con un golpe de garganta.'],
      quiz: _Q('¿Por qué una nota larga se cae al final?', ['Por falta de control del aire', 'Porque la nota es muy grave', 'Es normal y está bien'], 0,
          'Cuando se acaba o se descontrola el aire, la nota pierde altura. Se entrena administrando el aire.'),
      practice: ['notas_sostenidas'],
    ),
    _L(
      id: 'af-3',
      title: 'Subir y bajar sin desafinar',
      minutes: 5,
      theory: [
        'Al subir, la tendencia es quedar abajo; al bajar, la voz se "desinfla". Pensá las notas agudas más livianas (no más fuertes) y mantené el brillo al bajar.',
      ],
      keys: ['Subir: más liviano, pensar arriba.', 'Bajar: mantener el brillo.', 'Escalones exactos.'],
      mistakes: ['Empujar los agudos.', 'Dejar caer las notas graves.'],
      quiz: _Q('Para subir a un agudo conviene…', ['Más fuerte', 'Más liviano', 'Más grave'], 1,
          'Empujar con volumen tensa y desafina. Pensar la voz más liviana ayuda a llegar afinado.'),
      practice: ['afin_ascendente', 'afin_descendente'],
    ),
    _L(
      id: 'af-4',
      title: 'Intervalos',
      minutes: 5,
      theory: [
        'Un intervalo es la distancia entre dos notas. Reconocerlos ayuda a aprender melodías: la tercera mayor suena "alegre", la menor "triste", la quinta es "abierta" y la octava es la misma nota más arriba.',
      ],
      keys: ['Intervalo = distancia entre notas.', 'Pensar la nota de llegada antes de saltar.', 'Entrenarlos de oído y cantando.'],
      mistakes: ['Pasar por las notas del medio al saltar.', 'Saltar sin pensar la nota de llegada.'],
      quiz: _Q('¿Qué intervalo es "la misma nota más arriba"?', ['Quinta', 'Tercera', 'Octava'], 2,
          'La octava tiene el doble de frecuencia: suena como la misma nota, más aguda.'),
      practice: ['intervalos'],
      ear: true,
    ),
    _L(
      id: 'af-5',
      title: 'Escalas',
      minutes: 5,
      theory: [
        'La escala mayor (Do-Re-Mi-Fa-Sol-La-Si-Do) es la base de muchísimas melodías. Fijate que Mi-Fa y Si-Do están más cerca: son medios tonos.',
      ],
      keys: ['Do-Re-Mi-Fa-Sol-La-Si-Do.', 'Mi-Fa y Si-Do son medios tonos.', 'Primero lento, después más rápido.'],
      mistakes: ['Que el Fa quede bajo.', 'Acelerar antes de afinar.'],
      quiz: _Q('¿Entre qué notas hay medio tono en la escala mayor?', ['Do-Re y Sol-La', 'Mi-Fa y Si-Do', 'Re-Mi y La-Si'], 1,
          'En la escala mayor los medios tonos están entre el 3º y 4º grado (Mi-Fa) y entre el 7º y 8º (Si-Do).'),
      practice: ['escalas_mayores', 'solfeo'],
    ),
  ]),
  CourseModule('apoyo', 'Respiración y apoyo', 'respiracion', 'Administrar el aire para cantar frases completas.', [
    _L(
      id: 'ap-1',
      title: 'Exhalación controlada',
      minutes: 4,
      theory: ['Soltar el aire de a poco con "sss" o "fff" entrena el control que después usás al cantar frases largas.'],
      keys: ['"Sss" parejo.', 'Sin desinflarse de golpe.', 'Respiración tranquila.'],
      mistakes: ['Soltar todo el aire al principio.', 'Apretar la garganta para frenar el aire.'],
      quiz: _Q('El aire se regula mejor con…', ['La garganta apretada', 'El cuerpo (costillas y abdomen) y una salida pareja', 'Aguantando la respiración'], 1,
          'La garganta debe quedar libre; el control viene del cuerpo y de soltar el aire de forma pareja.'),
      practice: ['resp_exhalacion'],
    ),
    _L(
      id: 'ap-2',
      title: 'Del aire a la voz',
      minutes: 4,
      theory: ['Pasá de "sss" a "zzz" sin cambiar el flujo de aire: así aprendés a empezar las notas suaves, sin golpe de garganta.'],
      keys: ['Mismo flujo en "s" y en "z".', 'Inicio suave de la nota.', 'Nada de golpes.'],
      mistakes: ['Empezar las notas con un golpe.', 'Dejar escapar mucho aire (voz soplada).'],
      quiz: _Q('Un buen inicio de nota es…', ['Con un golpe fuerte', 'Suave y justo en la nota', 'Con mucho aire antes'], 1,
          'El inicio suave y equilibrado cuida la voz y suena más afinado.'),
      practice: ['resp_aire_voz'],
    ),
    _L(
      id: 'ap-3',
      title: 'Dónde respirar en una frase',
      minutes: 5,
      theory: ['Decidí antes dónde vas a respirar: en las pausas, entre frases, nunca en medio de una palabra. Una respiración rápida y silenciosa alcanza.'],
      keys: ['Planificar las respiraciones.', 'Respirar en las pausas.', 'Respiración rápida y silenciosa.'],
      mistakes: ['Quedarse sin aire en medio de la frase.', 'Respirar ruidosamente.'],
      quiz: _Q('¿Dónde conviene respirar?', ['En medio de una palabra', 'En las pausas entre frases', 'Cada dos notas'], 1,
          'Respirar en las pausas mantiene el sentido de la frase.'),
      practice: ['resp_fraseo'],
    ),
    _L(
      id: 'ap-4',
      title: 'Sostener frases largas',
      minutes: 5,
      theory: ['Para una frase larga no hace falta tomar el doble de aire: hace falta dosificarlo desde el principio y no empujar.'],
      keys: ['Dosificar desde el inicio.', 'Volumen cómodo.', 'Terminar la frase entera.'],
      mistakes: ['Empezar muy fuerte y quedarse sin aire.', 'Cortar el final.'],
      quiz: _Q('Para llegar al final de una frase larga…', ['Empezar fuerte', 'Dosificar el aire desde el principio', 'Cantar más rápido'], 1,
          'Administrar el aire desde el comienzo es lo que te permite terminar la frase.'),
      practice: ['respiracion', 'resistencia'],
    ),
    _L(
      id: 'ap-5',
      title: 'Ejercicios semiocluidos',
      minutes: 4,
      theory: ['Cantar con la boca casi cerrada (pajita, "vvv", trino) equilibra la presión del aire y descansa la voz. Son ideales para calentar y para enfriar.'],
      keys: ['Pajita, "vvv", "zzz" o trino.', 'Poco esfuerzo, mucho beneficio.', 'Sirven para calentar y enfriar.'],
      mistakes: ['Inflar las mejillas con la pajita.', 'Hacerlos fuerte.'],
      quiz: _Q('Los ejercicios semiocluidos sirven para…', ['Gritar más', 'Equilibrar la presión y descansar la voz', 'Cantar más grave'], 1,
          'Al estrechar la salida del aire, la voz trabaja con menos esfuerzo.'),
      practice: ['semiocluidos'],
    ),
  ]),
  CourseModule('resonancia', 'Resonancia y vocales', 'boca', 'Un sonido claro, con buen color y palabras que se entienden.', [
    _L(
      id: 're-1',
      title: 'Resonancia con "mmm"',
      minutes: 4,
      theory: ['El "mmm" con los labios cerrados te hace sentir la vibración en labios y nariz. Esa sensación de sonido "adelante" ayuda a cantar con menos esfuerzo.'],
      keys: ['Labios cerrados, dientes separados.', 'Sentir cosquilleo adelante.', 'Pasar de "mmm" a vocal sin perderlo.'],
      mistakes: ['Apretar los labios.', 'Empujar el sonido hacia la garganta.'],
      quiz: _Q('Con el "mmm" buscás…', ['Un cosquilleo en labios y nariz', 'Apretar la garganta', 'Cantar más fuerte'], 0,
          'Ese cosquilleo es la resonancia que da brillo y facilidad.'),
      practice: ['humming', 'resonancia'],
    ),
    _L(
      id: 're-2',
      title: 'Las cinco vocales',
      minutes: 5,
      theory: ['Cada vocal cambia la forma de la boca: la "a" es abierta, la "i" y la "e" son más brillantes, la "o" y la "u" son redondas. Cantar bien las vocales mejora el timbre y la afinación.'],
      keys: ['"A" abierta, "i/e" brillantes, "o/u" redondas.', 'Mandíbula suelta.', 'Cambiar de vocal sin cortar el sonido.'],
      mistakes: ['Cerrar la boca en los agudos.', 'Apretar la mandíbula.'],
      quiz: _Q('¿Qué vocales son "redondas"?', ['A y E', 'I y E', 'O y U'], 2,
          'En la "o" y la "u" los labios se redondean.'),
      practice: ['vocal_a', 'trans_vocalicas'],
    ),
    _L(
      id: 're-3',
      title: 'Mandíbula y lengua libres',
      minutes: 4,
      theory: ['Una mandíbula rígida o una lengua tensa cierran el espacio y aprietan la voz. La mandíbula "cuelga" y la punta de la lengua descansa detrás de los dientes de abajo.'],
      keys: ['Mandíbula suelta.', 'Lengua relajada.', 'Abrir lo necesario, sin forzar.'],
      mistakes: ['Abrir la boca exageradamente con fuerza.', 'Retraer la lengua hacia atrás.'],
      quiz: _Q('La punta de la lengua, en la mayoría de las vocales…', ['Va hacia atrás', 'Descansa detrás de los dientes de abajo', 'Toca el paladar'], 1,
          'Así la lengua no tapa la garganta y el sonido sale libre.'),
      practice: ['mandibula', 'lengua'],
    ),
    _L(
      id: 're-4',
      title: 'Dicción clara',
      minutes: 4,
      theory: ['Para que se entienda la letra: consonantes cortas y precisas, vocales largas. Las consonantes van rápido para que la voz siga sonando en la vocal.'],
      keys: ['Consonantes cortas.', 'Vocales largas.', 'Practicar trabalenguas lento y después rápido.'],
      mistakes: ['Alargar las consonantes.', 'Comerse los finales de palabra.'],
      quiz: _Q('En el canto, ¿qué se alarga?', ['Las consonantes', 'Las vocales', 'Las pausas'], 1,
          'La voz suena en las vocales; las consonantes son rápidas y precisas.'),
      practice: ['diccion'],
    ),
    _L(
      id: 're-5',
      title: 'Twang: brillo sin esfuerzo',
      minutes: 4,
      theory: ['El twang es un sonido brillante (como el "ñee" de un pato) que proyecta mucho con poco esfuerzo. Se usa en pop, musical y country, siempre suave.'],
      keys: ['"Ñee" suave y brillante.', 'Es brillo, no volumen.', 'Sin apretar.'],
      mistakes: ['Confundirlo con cantar nasal o fuerte.', 'Forzarlo.'],
      quiz: _Q('El twang aporta…', ['Brillo y proyección con poco esfuerzo', 'Más aire en la voz', 'Graves más profundos'], 0,
          'Es una configuración que da brillo y ayuda a proyectar sin empujar.'),
      practice: ['twang'],
    ),
  ]),
  CourseModule('registros', 'Registros', 'transiciones', 'Pecho, cabeza, falsete y mixta: unir toda tu voz.', [
    _L(
      id: 'rg-1',
      title: 'Voz de pecho',
      minutes: 4,
      theory: ['Es el registro con el que hablás: grave y medio, con cuerpo. Se siente vibrar en el pecho. Cantá como hablando, cómodo y apoyado.'],
      keys: ['Es tu voz hablada cantada.', 'Cómoda y apoyada.', 'No la lleves demasiado arriba.'],
      mistakes: ['Subir con voz de pecho hasta gritar.', 'Bajar la cabeza para los graves.'],
      quiz: _Q('La voz de pecho es…', ['El registro agudo y liviano', 'El registro de la voz hablada', 'Un efecto de distorsión'], 1,
          'Es el registro grave y medio, el que usás al hablar.'),
      practice: ['pecho'],
    ),
    _L(
      id: 'rg-2',
      title: 'Voz de cabeza',
      minutes: 4,
      theory: ['Es el registro agudo, más liviano. Se siente vibrar en la cabeza. Se desarrolla con "u" o "i" suaves, sin empujar desde el pecho.'],
      keys: ['Liviana.', 'Vocales "u" e "i" ayudan.', 'El volumen viene después.'],
      mistakes: ['Empujar el agudo con fuerza.', 'Abrir demasiado la boca.'],
      quiz: _Q('Para desarrollar la voz de cabeza conviene…', ['Volumen alto', '"U" o "i" livianas', 'Respirar menos'], 1,
          'Las vocales cerradas y livianas facilitan el registro agudo.'),
      practice: ['cabeza', 'falsete'],
    ),
    _L(
      id: 'rg-3',
      title: 'El pasaje (passaggio)',
      minutes: 5,
      theory: ['Entre el pecho y la cabeza hay una zona de cambio donde la voz puede "quebrarse". Se atraviesa achicando la voz, bajando el volumen y usando vocales cerradas.'],
      keys: ['Todos tenemos una zona de cambio.', 'Achicar la voz al llegar.', 'Sirenas y "ng" ayudan.'],
      mistakes: ['Empujar para no quebrar.', 'Evitar siempre esa zona.'],
      quiz: _Q('Para no quebrar en el pasaje…', ['Empujás más', 'Achicás la voz y bajás el volumen', 'Cantás más rápido'], 1,
          'Empujar provoca el quiebre; aligerar permite pasar suave.'),
      practice: ['sirenas', 'pasaje'],
    ),
    _L(
      id: 'rg-4',
      title: 'Voz mixta',
      minutes: 5,
      theory: ['La voz mixta coordina pecho y cabeza: llegás a los agudos con cuerpo, sin gritar ni quebrar. Se entrena con sílabas como "gug", "nei" o "mum".'],
      keys: ['Ni grito ni falsete: coordinación.', 'Más chica arriba, no más fuerte.', 'Sílabas "gug", "nei".'],
      mistakes: ['Confundir mixta con gritar.', 'Querer lograrla en un día.'],
      quiz: _Q('La voz mixta es…', ['Gritar agudos', 'Coordinar pecho y cabeza', 'Cantar en falsete siempre'], 1,
          'Es la coordinación de ambos registros para tener agudos con cuerpo.'),
      practice: ['mixta'],
    ),
    _L(
      id: 'rg-5',
      title: 'Unir toda la voz',
      minutes: 5,
      theory: ['El objetivo es que tu voz suene como una sola de abajo a arriba. Escalas y arpegios amplios, con volumen parejo, entrenan esa continuidad.'],
      keys: ['Una sola voz, sin escalones.', 'Volumen parejo.', 'Bajar el volumen en la zona de cambio.'],
      mistakes: ['Cambiar de color de golpe.', 'Forzar el rango.'],
      quiz: _Q('Una voz "unida" suena…', ['Como dos voces distintas', 'Continua de grave a agudo', 'Siempre fuerte'], 1,
          'Sin quiebres ni cambios bruscos de color entre registros.'),
      practice: ['uniformidad', 'transiciones'],
    ),
  ]),
  CourseModule('agilidad', 'Agilidad y adornos', 'melisma', 'Notas rápidas, melismas y runs.', [
    _L(
      id: 'ag-1',
      title: 'Arpegios',
      minutes: 4,
      theory: ['Un arpegio son las notas de un acorde una tras otra (Do-Mi-Sol-Do). Entrenan saltos limpios y la base de muchos adornos.'],
      keys: ['Notas del acorde una por una.', 'Saltos limpios.', 'Liviano arriba.'],
      mistakes: ['Deslizar entre las notas.', 'Empujar la nota más aguda.'],
      quiz: _Q('Do-Mi-Sol-Do es…', ['Una escala', 'Un arpegio', 'Un intervalo de segunda'], 1,
          'Son las notas del acorde de Do mayor una tras otra.'),
      practice: ['arpegios'],
    ),
    _L(
      id: 'ag-2',
      title: 'Melismas: varias notas en una sílaba',
      minutes: 5,
      theory: ['Un melisma es cantar varias notas sobre una misma vocal. Se empieza con 3 notas lentas y se suman notas y velocidad de a poco.'],
      keys: ['Una sola vocal, sin "h" entre notas.', 'Lento y exacto primero.', 'Sumar notas de a poco: 3, 5, 7, 9.'],
      mistakes: ['Acelerar antes de afinar.', 'Meter "ja-ja-ja" entre las notas.'],
      quiz: _Q('Para aprender un melisma…', ['Rápido desde el principio', 'Lento y exacto, después más rápido', 'Muy fuerte'], 1,
          'La velocidad llega sola cuando cada nota está afinada.'),
      practice: ['melisma'],
    ),
    _L(
      id: 'ag-3',
      title: 'La escala pentatónica',
      minutes: 4,
      theory: ['Es una escala de cinco notas (Do-Re-Mi-Sol-La) que casi nunca suena "mal". Es la base de los runs del pop, el soul y el R&B.'],
      keys: ['Cinco notas.', 'Base de runs y riffs.', 'Mayor y menor.'],
      mistakes: ['Agregar notas que no son de la escala sin querer.', 'Ir muy rápido.'],
      quiz: _Q('¿Cuántas notas tiene la pentatónica?', ['Siete', 'Cinco', 'Tres'], 1,
          '"Penta" significa cinco.'),
      practice: ['pentatonicas'],
    ),
    _L(
      id: 'ag-4',
      title: 'Runs y riffs',
      minutes: 5,
      theory: ['Un run es una secuencia rápida de notas (casi siempre pentatónica); un riff, una frase corta para repetir. Se aprenden nota por nota en "Lento" y después se aceleran.'],
      keys: ['Dividir en partes.', 'Usar velocidad lenta.', 'Voz liviana.'],
      mistakes: ['Empujar los runs.', 'Borronear las notas por ir rápido.'],
      quiz: _Q('Si un run se "borronea"…', ['Lo hacés más fuerte', 'Bajás la velocidad', 'Lo cantás más grave'], 1,
          'Volver a velocidad lenta hasta que cada nota salga clara.'),
      practice: ['runs', 'riffs'],
    ),
    _L(
      id: 'ag-5',
      title: 'Ornamentos',
      minutes: 4,
      theory: ['Los ornamentos son adornos cortos: apoyaturas (una nota que cae a la principal), mordentes (ida y vuelta rápida) y grupetos (un giro). Embellecen la melodía sin taparla.'],
      keys: ['El adorno es liviano.', 'La nota principal manda.', 'Usarlos con medida.'],
      mistakes: ['Adornar todas las notas.', 'Desafinar la nota principal.'],
      quiz: _Q('En un ornamento, ¿qué nota es la importante?', ['El adorno', 'La nota principal', 'La más aguda'], 1,
          'El adorno decora; la nota principal es la que tiene que quedar clara y afinada.'),
      practice: ['ornamentos', 'mordentes'],
    ),
  ]),
  CourseModule('expresion', 'Expresión', 'vibrato', 'Dinámicas, vibrato y fraseo: cantar con emoción.', [
    _L(
      id: 'ex-1',
      title: 'Dinámicas: suave y fuerte',
      minutes: 4,
      theory: ['Cambiar el volumen (piano, forte, crescendo, diminuendo) le da vida a la canción. El volumen sale del aire, no de apretar la garganta, y la afinación no se mueve.'],
      keys: ['Volumen con el aire.', 'La afinación no cambia.', 'Misma distancia al micrófono.'],
      mistakes: ['Desafinar al bajar el volumen.', 'Gritar para el forte.'],
      quiz: _Q('Un crescendo es…', ['Bajar el volumen', 'Subir el volumen de a poco', 'Cantar más rápido'], 1,
          'Crescendo = ir creciendo en volumen.'),
      practice: ['dinamicas', 'crescendo'],
    ),
    _L(
      id: 'ex-2',
      title: 'Qué es el vibrato',
      minutes: 4,
      theory: ['El vibrato es una ondulación suave y regular de la nota (unas 5 a 7 por segundo) que aparece cuando la voz está libre. No se fabrica moviendo la mandíbula ni el abdomen.'],
      keys: ['Ondulación natural de 5-7 por segundo.', 'Aparece con la voz libre.', 'No es obligatorio.'],
      mistakes: ['Sacudir la mandíbula para "hacer" vibrato.', 'Pensar que sin vibrato se canta mal.'],
      quiz: _Q('El vibrato natural…', ['Se hace moviendo la mandíbula', 'Aparece cuando la voz está libre', 'Es un defecto'], 1,
          'Es el resultado de una voz libre y bien apoyada.'),
      practice: ['vib_reconocer', 'vibrato'],
    ),
    _L(
      id: 'ex-3',
      title: 'Legato y staccato',
      minutes: 4,
      theory: ['Legato es unir las notas sin cortar el sonido; staccato es cantarlas cortas y separadas. Saber hacer ambas te da control y carácter.'],
      keys: ['Legato: el aire no se corta.', 'Staccato: notas cortas y afinadas.', 'Elegir según la frase.'],
      mistakes: ['Cortar el aire en el legato.', 'Golpear la garganta en el staccato.'],
      quiz: _Q('Legato es…', ['Notas cortas', 'Notas unidas sin cortes', 'Cantar fuerte'], 1,
          'Legato = ligado: una línea continua de sonido.'),
      practice: ['legato_puro', 'staccato'],
    ),
    _L(
      id: 'ex-4',
      title: 'Fraseo',
      minutes: 5,
      theory: ['Frasear es darle intención a la frase: hacia dónde va, qué palabra se destaca y cómo termina. Una frase bien cantada tiene un punto más alto y un final cuidado.'],
      keys: ['Cada frase tiene una dirección.', 'Destacar la palabra importante.', 'Cerrar las frases, no cortarlas.'],
      mistakes: ['Cantar todas las notas igual.', 'Cortar los finales.'],
      quiz: _Q('Un buen final de frase…', ['Se corta de golpe', 'Se termina con cuidado', 'Se grita'], 1,
          'Cerrar la frase con control le da sentido y musicalidad.'),
      practice: ['fraseo', 'dinamica_expresiva'],
    ),
    _L(
      id: 'ex-5',
      title: 'Glissando y portamento',
      minutes: 4,
      theory: ['El glissando desliza la voz de una nota a otra pasando por todas las alturas; el portamento es un deslizamiento breve y expresivo. Usalos como recurso, no en todas las notas.'],
      keys: ['Deslizar sin cortar el aire.', 'Portamento: breve y expresivo.', 'Con medida.'],
      mistakes: ['Deslizar en todas las notas.', 'Quebrar en el medio del glissando.'],
      quiz: _Q('Un glissando…', ['Salta directo a la nota', 'Pasa por todas las alturas intermedias', 'Repite la nota'], 1,
          'Es un deslizamiento continuo entre dos notas.'),
      practice: ['glissando', 'portamento'],
    ),
  ]),
  CourseModule('estilos', 'Estilos y canciones', 'fraseo', 'Aplicar todo en melodías y estilos.', [
    _L(
      id: 'es-1',
      title: 'Tu primera melodía completa',
      minutes: 5,
      theory: ['Juntá todo: respiración, afinación y fraseo en una melodía conocida. Empezá por melodías sencillas y en tu tono.'],
      keys: ['Melodías sencillas primero.', 'Respirar en las pausas.', 'Afinación y final de frase.'],
      mistakes: ['Elegir una canción demasiado difícil para empezar.', 'Cantar fuera de tu tono.'],
      quiz: _Q('Para empezar con canciones conviene…', ['La más difícil', 'Melodías sencillas y en tu tono', 'Solo agudos'], 1,
          'Lo sencillo y cómodo permite aplicar la técnica sin tensión.'),
      practice: ['melodias_infantiles', 'melodias_populares'],
    ),
    _L(
      id: 'es-2',
      title: 'Cantar pop',
      minutes: 4,
      theory: ['El pop pide afinación precisa, dicción clara, frases rítmicas y un sonido cercano, casi hablado.'],
      keys: ['Afinación y ritmo.', 'Dicción clara.', 'Sonido cercano.'],
      mistakes: ['Sobreactuar con demasiados adornos.', 'Perder el ritmo.'],
      quiz: _Q('Lo más importante en el pop es…', ['Muchos adornos', 'Afinación, ritmo y claridad', 'Volumen máximo'], 1,
          'Una melodía clara, afinada y rítmica es la base del pop.'),
      practice: ['pop', 'riffs'],
    ),
    _L(
      id: 'es-3',
      title: 'Baladas',
      minutes: 4,
      theory: ['La balada se apoya en el legato, las notas largas, las dinámicas y el vibrato en los finales. Es contar una historia despacio.'],
      keys: ['Legato.', 'Notas largas con final libre.', 'Dinámicas suaves.'],
      mistakes: ['Cortar las frases.', 'Cantar todo al mismo volumen.'],
      quiz: _Q('¿Dónde suele aparecer el vibrato en una balada?', ['En las notas cortas', 'En las notas largas del final', 'Nunca'], 1,
          'Las notas largas, sobre todo al final de frase, son donde el vibrato luce.'),
      practice: ['baladas', 'vib_final'],
    ),
    _L(
      id: 'es-4',
      title: 'Soul y R&B',
      minutes: 5,
      theory: ['Melismas, runs pentatónicos, dinámicas y mucha intención. La agilidad se construye despacio y con voz liviana.'],
      keys: ['Pentatónica y runs.', 'Intención en cada frase.', 'Voz liviana para la agilidad.'],
      mistakes: ['Imitar runs muy rápidos sin base.', 'Empujar la voz.'],
      quiz: _Q('La base de los runs de soul y R&B es…', ['La escala cromática', 'La pentatónica', 'El falsete'], 1,
          'La mayoría de los runs recorren la escala pentatónica.'),
      practice: ['soul', 'rnb'],
    ),
    _L(
      id: 'es-5',
      title: 'Micrófono y escenario',
      minutes: 4,
      theory: ['Un puño de distancia para cantar normal; alejá el micrófono en los fuertes y acercalo en los suaves. Para la "p" y la "b", giralo apenas.'],
      keys: ['Un puño de distancia.', 'Fuerte: alejar. Suave: acercar.', 'Explosivas: girar apenas.'],
      mistakes: ['Pegar el micrófono a la boca en los fuertes.', 'Moverlo sin control.'],
      quiz: _Q('Para una nota muy fuerte, el micrófono…', ['Se acerca', 'Se aleja un poco', 'Se tapa'], 1,
          'Alejarlo evita que el sonido sature.'),
      practice: ['microfono'],
    ),
  ]),
];

/// Avance del curso (lecciones completadas).
class CourseProgress {
  static const _key = 'singing_course_v1';
  static Future<Set<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      return raw == null ? {} : {for (final x in jsonDecode(raw) as List) x as String};
    } catch (_) {
      return {};
    }
  }

  static Future<void> complete(String lessonId) async {
    final s = await load();
    s.add(lessonId);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(s.toList()));
    } catch (_) {}
  }

  static List<CourseLesson> get allLessons => [for (final m in singingCourse) ...m.lessons];

  /// La proxima leccion por hacer (null si terminaste el curso).
  static CourseLesson? next(Set<String> done) {
    for (final l in allLessons) {
      if (!done.contains(l.id)) return l;
    }
    return null;
  }

  /// Las lecciones se abren en orden.
  static bool unlocked(CourseLesson l, Set<String> done) {
    final all = allLessons;
    final i = all.indexOf(l);
    return i == 0 || done.contains(all[i - 1].id) || done.contains(l.id);
  }
}
