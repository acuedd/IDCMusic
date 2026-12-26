/// Devocionales de respaldo, por tema, para los mensajes que no tienen uno
/// propio en `devotionals.dart`. No comentan un versículo concreto. Autoría
/// propia de Acaplayer; REVISAR ANTES DE PUBLICAR.
///
/// No llevan `songIds` ni `keywords`: el canto se sigue eligiendo por las
/// palabras clave del mensaje.
library;

import 'devotionals.dart';

/// Tema de reserva cuando ninguna palabra clave del mensaje encaja.
const kGeneralTheme = 'general';

/// Palabras clave de los mensajes que pertenecen a cada tema.
const Map<String, List<String>> kThemeKeywords = {
  'amor': [
    'amor',
    'misericordia',
    'compasion',
    'bondad',
    'unidad',
    'unidos',
    'hermanos',
    'hermano',
    'amigo',
    'amigos',
    'amistad',
    'projimo',
    'servir',
    'servicio',
    'dar',
    'generosidad',
    'caridad',
    'comunidad',
    'companero',
    'piedad',
    'corazon',
    'hijos',
    'padre',
    'amado',
    'mandamiento',
    'armonia',
  ],
  'paz': [
    'paz',
    'descanso',
    'quietud',
    'calma',
    'consuelo',
    'afan',
    'carga',
    'cargas',
    'cansancio',
    'alma',
    'refugio',
    'abrigo',
    'cuidado',
    'suavidad',
    'mansedumbre',
    'contentamiento',
    'tormenta',
  ],
  'confianza': [
    'confianza',
    'pastor',
    'ovejas',
    'roca',
    'escudo',
    'torre',
    'proteccion',
    'guardar',
    'socorro',
    'ayuda',
    'fiel',
    'fidelidad',
    'promesa',
    'promesas',
    'provision',
    'posible',
    'ancla',
    'angeles',
    'cercano',
    'cerca',
    'presencia',
  ],
  'alabanza': [
    'alabanza',
    'cantar',
    'cancion',
    'cantando',
    'cantad',
    'cantare',
    'alabad',
    'alabare',
    'alabar',
    'alabado',
    'alabando',
    'adoracion',
    'himnos',
    'himno',
    'musica',
    'melodia',
    'voz',
    'labios',
    'aleluya',
    'bendecire',
    'bendecir',
    'bendito',
    'gloria',
    'honor',
    'honra',
    'nombre',
    'culto',
    'congregacion',
    'santuario',
    'templo',
  ],
  'fe': [
    'fe',
    'salvacion',
    'salvar',
    'cristo',
    'jesus',
    'cruz',
    'resurreccion',
    'encarnacion',
    'evangelio',
    'vida eterna',
    'vida',
    'confesar',
    'testimonio',
    'testigos',
    'buenas nuevas',
    'nuevas',
    'rescate',
    'cordero',
    'libertador',
    'libertad',
    'duda',
  ],
  'gozo': ['gozo', 'alegria', 'jubilo', 'baile', 'celebrar', 'bienaventurado', 'abundancia', 'victoria', 'vencer'],
  'esperanza': [
    'esperanza',
    'esperar',
    'futuro',
    'planes',
    'manana',
    'alba',
    'nuevo',
    'renovacion',
    'florecer',
    'eterno',
    'cielo',
    'cielos',
    'reino',
    'llanto',
    'lagrimas',
    'quebranto',
    'angustia',
    'dolor',
    'sanidad',
    'heridas',
    'vejez',
  ],
  'fortaleza': [
    'fortaleza',
    'fuerza',
    'fuerzas',
    'fuerte',
    'valiente',
    'animo',
    'firme',
    'perseverar',
    'paciencia',
    'prueba',
    'batalla',
    'carrera',
    'meta',
    'trabajo',
    'poder',
    'enemigos',
    'librar',
  ],
  'perdon': [
    'perdon',
    'gracia',
    'arrepentimiento',
    'rebelion',
    'limpio',
    'puro',
    'santidad',
    'santo',
    'humildad',
    'reconciliacion',
    'clemente',
    'entrega',
    'barro',
    'alfarero',
    'integridad',
    'obediencia',
  ],
  'gratitud': [
    'gratitud',
    'gracias',
    'beneficios',
    'bendicion',
    'dadiva',
    'maravillas',
    'maravillosas',
    'maravilla',
    'creacion',
    'creador',
    'hacedor',
    'obra',
    'obras',
    'grande',
    'grandeza',
    'bueno',
    'memoria',
  ],
  'palabra': [
    'palabra',
    'palabras',
    'verbo',
    'escritura',
    'escrituras',
    'ley',
    'ensenar',
    'sabiduria',
    'entendimiento',
    'consejo',
    'verdad',
    'luz',
    'lampara',
    'camino',
    'caminos',
    'senda',
    'pasos',
    'conocer',
    'mente',
    'pensar',
    'pensamientos',
    'decisiones',
    'temor',
  ],
  'oracion': [
    'oracion',
    'clamor',
    'pedir',
    'buscar',
    'escuchar',
    'oir',
    'respuesta',
    'rostro',
    'sed',
    'deseo',
    'examen'
  ],
};

const Map<String, List<Devotional>> kThemeDevotionals = {
  'amor': [
    Devotional(
      reflection:
          'El amor de Dios llega primero. No hace falta ganarlo antes de recibirlo, ni se apaga por un mal día. Cuando lo recuerdas, cambia la forma en que miras a los demás: ya no necesitas que merezcan tu paciencia para ofrecerla. Piensa hoy en una persona a la que te cueste tratar y haz por ella un gesto sencillo, sin esperar respuesta.',
      prayer: 'Padre, gracias por amarme primero. Enséñame a amar con paciencia a quienes hoy tengo cerca. Amén.',
    ),
    Devotional(
      reflection:
          'Amar no siempre se siente; muchas veces se decide. Se nota en escuchar sin interrumpir, en llamar a quien está solo, en callar la respuesta hiriente. Dios no amó de lejos ni solo con palabras. Busca hoy una ocasión concreta para servir, aunque sea pequeña. Después canta sabiendo que ese gesto también es parte de tu adoración.',
      prayer: 'Señor, que mi amor se vea en lo que hago y no solo en lo que digo. Amén.',
    ),
    Devotional(
      reflection:
          'Hay días en que uno duda de ser querido, sobre todo después de fallar o de sentirse olvidado. El amor de Dios no depende de tu ánimo ni de tu rendimiento. Detente un momento y recuerda una ocasión en la que te cuidó. Que ese recuerdo sostenga lo que hoy no entiendes, y compártelo con alguien que lo necesite.',
      prayer: 'Dios mío, ayúdame a descansar en tu amor cuando me sienta lejos de ti. Amén.',
    ),
    Devotional(
      reflection:
          'Cuando la iglesia canta a voces, cada parte es distinta y ninguna sobra. El amor entre hermanos se parece a eso: no pide que todos sean iguales, sino que cada uno escuche al otro para sonar juntos. Piensa en alguien de tu congregación con quien casi no hablas. Acércate hoy y pregúntale cómo está.',
      prayer: 'Padre, une nuestros corazones y quita de mí lo que separa. Amén.',
    ),
    Devotional(
      reflection:
          'La misericordia mira la necesidad antes que la culpa. Así te ha tratado Dios, con una paciencia que no se agota de una mañana a otra. Recibirla también compromete: quien ha sido tratado con bondad puede tratar igual. Revisa hoy si guardas una queja contra alguien y da el primer paso para acercarte.',
      prayer: 'Señor, hazme tan compasivo con otros como tú lo has sido conmigo. Amén.',
    ),
    Devotional(
      reflection:
          'La paciencia es una de las primeras formas del amor. Se pone a prueba en casa, donde hay más confianza y menos cuidado al hablar. Antes de contestar con dureza, espera un momento y recuerda cuántas veces Dios te ha esperado a ti. Hoy escoge una conversación difícil y entra en ella dispuesto a escuchar primero.',
      prayer: 'Señor, dame paciencia con los de mi casa y suaviza mis palabras. Amén.',
    ),
    Devotional(
      reflection:
          'El amor también sabe estar presente sin tener respuestas. Quien sufre no siempre necesita consejos; muchas veces basta con que alguien se siente a su lado y no tenga prisa. Piensa en quién está pasando por una enfermedad o una pérdida. Visítalo o llámalo, y deja que hable o calle según quiera.',
      prayer: 'Padre, enséñame a acompañar sin prisa a quien hoy sufre. Amén.',
    ),
    Devotional(
      reflection:
          'Es fácil ser amable con quienes nos tratan bien. Jesús fue más lejos y pidió orar por los que hacen daño. Eso no obliga a aprobar la injusticia ni a exponerte otra vez, pero sí a soltar el deseo de venganza. Ora hoy, con pocas palabras, por alguien que te haya herido.',
      prayer: 'Dios mío, bendice a quien me ha dañado y libra mi corazón del rencor. Amén.',
    ),
    Devotional(
      reflection:
          'Las familias y las iglesias se sostienen con muchos gestos que casi nadie nota: preparar la comida, ordenar las sillas, esperar a quien llega tarde. Ese servicio callado también es amor. Agradece hoy a alguien que suele servir sin que se lo pidan, y ayúdale en algo para que descanse un poco.',
      prayer: 'Señor, gracias por quienes sirven en silencio. Hazme uno de ellos. Amén.',
    ),
    Devotional(
      reflection:
          'Amar al prójimo incluye a quien no conoces bien: el vecino, el compañero nuevo, el visitante que se sienta al fondo. Un saludo sincero puede ser la primera señal de que no está solo. Mira hoy a tu alrededor, acércate a alguien que suela quedar aparte y hazle sentir que es bienvenido.',
      prayer: 'Padre, abre mis ojos para ver a quien está solo y dame valor para acercarme. Amén.',
    ),
  ],
  'paz': [
    Devotional(
      reflection:
          'La paz que Dios da no espera a que todo esté resuelto. Puede acompañarte con la agenda llena y con preguntas sin respuesta. Antes de seguir con el día, nombra aquello que te tiene inquieto y entrégaselo en oración. No tienes que cargarlo a solas. Luego elige un canto y escúchalo sin hacer otra cosa.',
      prayer: 'Padre, te entrego lo que me inquieta. Guarda mi corazón y mi mente en tu paz. Amén.',
    ),
    Devotional(
      reflection:
          'El descanso también es un acto de confianza. Quien no puede soltar nada termina creyendo que todo depende de sus manos. Dios sigue obrando mientras duermes y cuando te detienes. Aparta hoy unos minutos sin pantalla ni prisa, respira y recuerda quién sostiene tu vida. Volverás a tus tareas con otro ánimo.',
      prayer: 'Señor, enséñame a descansar en ti sin sentir que lo pierdo todo. Amén.',
    ),
    Devotional(
      reflection:
          'El cansancio hace que todo parezca más grande. Jesús invitó a los trabajados y cargados a ir a él, no a esforzarse más antes de acercarse. Puedes llegar tal como estás, con pocas palabras. Di con sencillez qué peso traes hoy. Si conoces a alguien que también anda cansado, ofrécele una mano.',
      prayer: 'Jesús, vengo cansado. Dame descanso y enséñame a llevar tu yugo. Amén.',
    ),
    Devotional(
      reflection:
          'La preocupación ensaya una y otra vez lo que todavía no ha pasado. La oración hace otra cosa: pone el asunto delante de quien sí conoce el mañana. Escribe o di en voz alta lo que más te ocupa hoy. Separa lo que puedes hacer de lo que no, haz lo primero y deja lo segundo con Dios.',
      prayer: 'Dios mío, dame calma para hacer mi parte y confianza para dejarte la tuya. Amén.',
    ),
    Devotional(
      reflection:
          'Hay refugio en Dios cuando las noticias, las deudas o las discusiones hacen ruido. Refugiarse no es huir de la vida, sino encontrar un lugar firme desde donde enfrentarla. Busca hoy un momento de silencio, aunque sea corto, y repite despacio una frase de un canto que conozcas. Deja que te acompañe el resto del día.',
      prayer: 'Señor, sé mi refugio hoy y haz de mí una persona que lleva paz. Amén.',
    ),
  ],
  'confianza': [
    Devotional(
      reflection:
          'Confiar no es saber cómo terminará todo, sino saber con quién vas. Muchas decisiones se toman sin ver el final del camino, y eso asusta. Mira hacia atrás: hubo momentos que parecían sin salida y aquí estás. El mismo Dios que te acompañó entonces está hoy contigo. Da el siguiente paso, aunque sea pequeño.',
      prayer: 'Padre, confío en ti lo que no alcanzo a ver. Guíame paso a paso. Amén.',
    ),
    Devotional(
      reflection:
          'Las promesas de Dios no se gastan con el tiempo. La gente puede olvidar lo que dijo o no poder cumplirlo, pero él permanece fiel incluso cuando tu fe tiembla. Si hoy esperas algo desde hace mucho, no interpretes el silencio como abandono. Sigue orando, sigue cantando y permite que otros creyentes te acompañen en la espera.',
      prayer: 'Señor, tú eres fiel. Sostén mi confianza mientras espero. Amén.',
    ),
    Devotional(
      reflection:
          'Una roca no quita la tormenta, pero permite mantenerse en pie mientras pasa. Así es apoyarse en Dios: el problema puede seguir ahí y aun así no arrastrarte. Piensa en qué sueles apoyarte cuando algo falla, sea dinero, opiniones o tus propias fuerzas. Vuelve hoy tu peso hacia aquello que no se mueve.',
      prayer: 'Dios mío, sé mi roca y líbrame de apoyarme en lo que no sostiene. Amén.',
    ),
    Devotional(
      reflection:
          'No estás solo en lo que hoy te toca enfrentar. Dios no observa desde lejos; está cerca de quienes lo buscan. A veces su ayuda llega por medio de una persona, una palabra oportuna o una puerta que se abre sin esperarlo. Ten los ojos abiertos y no te avergüences de pedir ayuda cuando la necesites.',
      prayer: 'Señor, gracias por estar cerca. Ayúdame a reconocer tu mano en este día. Amén.',
    ),
    Devotional(
      reflection:
          'Entregar una preocupación y volver a tomarla a la media hora es muy común. No te desanimes por eso. La confianza se aprende repitiendo el gesto, cada vez que haga falta. Cuando hoy regrese la inquietud, respira, dile a Dios que se la dejas otra vez y continúa con lo que tienes delante.',
      prayer: 'Padre, vuelvo a poner en tus manos lo que tanto me cuesta soltar. Amén.',
    ),
  ],
  'alabanza': [
    Devotional(
      reflection:
          'Alabar no exige tener una buena voz ni un buen día. La alabanza pone la mirada en quién es Dios, y eso no cambia con el ánimo. A veces se canta con alegría y otras casi sin fuerzas, y ambas cosas cuentan. Elige hoy un canto conocido y cántalo completo, pensando en cada frase.',
      prayer: 'Señor, recibe mi alabanza, con la voz y las fuerzas que hoy tengo. Amén.',
    ),
    Devotional(
      reflection:
          'Cantar a capela deja al descubierto lo más sencillo: la voz y el corazón. No hay nada detrás de lo que esconderse. Por eso vale la pena atender a las palabras y no solo a la melodía. Escucha hoy un himno despacio y quédate con una línea. Conviértela en tu oración durante el día.',
      prayer: 'Padre, que mi corazón diga de verdad lo que mi boca canta. Amén.',
    ),
    Devotional(
      reflection:
          'Los cantos que aprendemos se quedan en la memoria y vuelven cuando más falta hacen: en el hospital, en el viaje, en una noche sin sueño. Sembrar alabanza hoy es preparar consuelo para mañana. Repasa un himno que casi hayas olvidado, o enseña uno a un niño o a un hermano nuevo.',
      prayer: 'Dios mío, llena mi memoria de cantos que hablen de ti. Amén.',
    ),
    Devotional(
      reflection:
          'La alabanza no es solo un momento de la reunión. También sucede en la cocina, en el camino al trabajo o al terminar la jornada. Cuando reconoces a Dios en lo cotidiano, el día deja de ser una lista de pendientes. Busca tres razones para alabarlo antes de que anochezca y dilas en voz alta.',
      prayer: 'Señor, que en lo ordinario de mi día haya lugar para tu nombre. Amén.',
    ),
    Devotional(
      reflection:
          'Cuando cantas con otros, tu voz anima a quien quizá no puede cantar. Alguien a tu lado puede estar atravesando algo que no sabes, y tu alabanza le recuerda que Dios sigue siendo digno. Canta con intención la próxima vez que se reúna la iglesia, y hoy comparte un canto con alguien.',
      prayer: 'Padre, usa mi voz para honrarte y para levantar a otros. Amén.',
    ),
    Devotional(
      reflection:
          'Hay alabanza que nace después de una larga noche. No suena igual que la de los días fáciles, pero tiene la firmeza de quien ha comprobado que Dios no lo dejó. Recuerda una etapa que creías no superar y canta por ella. Tu testimonio puede dar ánimo a quien todavía está en medio.',
      prayer: 'Señor, te alabo porque me sostuviste cuando yo no tenía fuerzas. Amén.',
    ),
    Devotional(
      reflection:
          'El nombre de Dios merece decirse con respeto y con cariño. Pronunciarlo sin pensar es un hábito que se adquiere pronto. Hoy detente en lo que sabes de él: que es santo, justo, fiel y cercano. Toma cada una de esas palabras, piensa dónde la has visto en tu vida y adóralo por ello.',
      prayer: 'Padre, santificado sea tu nombre en mi boca y en mi conducta. Amén.',
    ),
    Devotional(
      reflection:
          'Aprender una parte nueva, sea soprano, contralto, tenor o bajo, pide paciencia. Se ensaya, se falla y se vuelve a empezar. Ese esfuerzo puede ser una ofrenda cuando se hace para Dios y para edificar a otros. Dedica unos minutos a practicar un canto y ofrece también el intento imperfecto.',
      prayer: 'Señor, recibe mi esfuerzo y úsalo para edificar a tu iglesia. Amén.',
    ),
    Devotional(
      reflection:
          'La alabanza se contagia. Un niño que escucha cantar en su casa aprende que Dios es parte de la vida diaria, no solo de un día de la semana. No hace falta un programa: basta entonar algo conocido mientras se trabaja o antes de dormir. Invita hoy a alguien de tu familia a cantar contigo.',
      prayer: 'Dios mío, que en mi casa nunca falte un canto para ti. Amén.',
    ),
    Devotional(
      reflection:
          'Cantar de corazón pide que la vida acompañe a la voz. Es posible sonar muy bien y guardar al mismo tiempo un enojo o una mentira. Antes de tu próximo canto, revisa si hay algo que confesar o alguien con quien reconciliarte. Después canta con la libertad de quien no esconde nada.',
      prayer: 'Señor, limpia mi interior para que mi alabanza te agrade. Amén.',
    ),
  ],
  'fe': [
    Devotional(
      reflection:
          'La fe no consiste en no tener preguntas, sino en llevarlas a Dios en vez de alejarte con ellas. Un hombre le dijo a Jesús que creía y le pidió ayuda para su incredulidad, y fue escuchado. Si hoy tu fe se siente pequeña, preséntala tal como está. Él puede hacerla crecer.',
      prayer: 'Señor, creo; ayuda mi incredulidad y fortalece lo que hoy flaquea. Amén.',
    ),
    Devotional(
      reflection:
          'La salvación es un regalo que costó mucho a quien lo da. Por eso no se vive con orgullo ni con miedo, sino con gratitud. Recuerda cómo conociste el evangelio y quién te habló de él. Tal vez hoy haya alguien esperando que tú le cuentes con sencillez lo que Cristo ha hecho por ti.',
      prayer: 'Jesús, gracias por salvarme. Dame ocasión y valor para hablar de ti. Amén.',
    ),
    Devotional(
      reflection:
          'Seguir a Cristo se decide cada día en cosas concretas: decir la verdad cuando cuesta, devolver bien por mal, apartar tiempo para Dios. La fe que solo se declara se enfría; la que se practica madura. Elige hoy una obediencia pendiente, algo que sabes que debes hacer, y no la dejes para mañana.',
      prayer: 'Padre, que mi fe se note en mis decisiones de hoy. Amén.',
    ),
    Devotional(
      reflection:
          'Creer es apoyarse en lo que Dios ha hecho, no en lo bien que uno se siente. Los sentimientos suben y bajan; la cruz y la tumba vacía permanecen. Cuando el ánimo te diga que todo está perdido, recuerda esos hechos. Canta un himno sobre la obra de Cristo y deja que ordene tus pensamientos.',
      prayer: 'Señor, afirma mi corazón en lo que tú ya hiciste por mí. Amén.',
    ),
    Devotional(
      reflection:
          'La vida nueva no borra de golpe las luchas antiguas. Sin embargo, ya no las enfrentas como antes: tienes perdón, un Señor y una familia en la fe. Si tropiezas, levántate y vuelve. Busca a un hermano con quien orar esta semana, porque la fe también se sostiene acompañada. Dios no ha terminado contigo.',
      prayer: 'Cristo, camina conmigo y no permitas que me aparte de ti. Amén.',
    ),
  ],
  'gozo': [
    Devotional(
      reflection:
          'El gozo que viene de Dios no es lo mismo que estar de buen humor. Puede convivir con el cansancio y aun con la tristeza, porque nace de saber que perteneces a él. No fuerces una sonrisa. Recuerda hoy una razón firme para alegrarte, una que nadie pueda quitarte, y vuelve a ella cuando el día pese.',
      prayer: 'Señor, devuélveme el gozo de tu salvación. Amén.',
    ),
    Devotional(
      reflection:
          'La alegría crece cuando se comparte. Una buena noticia contada, una comida en compañía o un canto entre amigos dejan una huella que dura. No guardes para después lo que hoy puedes celebrar. Cuenta a alguien algo bueno que Dios hizo contigo y alégrate también con lo que esa persona te cuente.',
      prayer: 'Padre, gracias por las alegrías que me das. Hazme compartirlas con otros. Amén.',
    ),
    Devotional(
      reflection:
          'A veces esperamos un gran acontecimiento para alegrarnos y pasamos de largo ante lo que ya está: el pan de hoy, un rostro querido, la posibilidad de cantar. Este día también lo hizo el Señor. Míralo despacio y anota un detalle que normalmente no habrías notado. Ahí empieza a menudo la alegría.',
      prayer: 'Dios mío, abre mis ojos para alegrarme en lo que hoy me regalas. Amén.',
    ),
    Devotional(
      reflection:
          'Si hoy no sientes alegría, no tienes que fingirla. Los salmos empiezan muchas veces en queja y terminan en alabanza, y el camino pasa por hablar con Dios con franqueza. Dile cómo estás. Luego escucha un canto alegre sin exigirte nada y permite que la esperanza vuelva poco a poco.',
      prayer: 'Señor, conoces mi ánimo. Convierte con tu paciencia mi tristeza en gozo. Amén.',
    ),
    Devotional(
      reflection:
          'Comparar apaga el gozo con rapidez. Mientras miras lo que otros tienen, dejas de ver lo que se te ha dado. Dios no reparte vidas idénticas ni se equivoca con la tuya. Da gracias por tres cosas propias y alégrate sinceramente por el logro de alguien más. Así el gozo vuelve a tener espacio.',
      prayer: 'Padre, líbrame de la comparación y dame un corazón contento. Amén.',
    ),
  ],
  'esperanza': [
    Devotional(
      reflection:
          'La esperanza cristiana no es pensar que todo saldrá como deseas. Es saber que Dios no abandona la historia, ni la del mundo ni la tuya, y que la última palabra es suya. Si algo hoy parece cerrado, no lo des por terminado. Ora por ello una vez más y haz el bien que esté a tu alcance.',
      prayer: 'Señor, mantén viva mi esperanza cuando no vea salida. Amén.',
    ),
    Devotional(
      reflection:
          'Esperar cuesta, porque parece que no ocurre nada. Sin embargo, mucho crece sin ruido, como la semilla bajo la tierra. Durante la espera Dios también trabaja en quien espera. No midas este tiempo solo por lo que falta. Pregúntate qué puedes aprender hoy y a quién puedes servir mientras tanto.',
      prayer: 'Padre, dame paciencia para esperar en ti sin amargarme. Amén.',
    ),
    Devotional(
      reflection:
          'Dios está cerca de los quebrantados. No desprecia las lágrimas ni pide que las escondas. Si hoy llevas una pérdida o una herida, puedes llorarla delante de él. La esperanza no niega el dolor; asegura que no durará para siempre. Permite que alguien de confianza te acompañe. No tienes que atravesarlo a solas.',
      prayer: 'Dios de consuelo, abraza mi dolor y sostenme hasta que pase la noche. Amén.',
    ),
    Devotional(
      reflection:
          'Cada mañana ofrece un comienzo que no se había estrenado. Lo de ayer puede dejar consecuencias, pero no tiene que dirigir todo lo que hagas hoy. Las misericordias de Dios se renuevan y con ellas la posibilidad de intentarlo otra vez. Elige una cosa que quieras hacer distinto y empiézala ahora.',
      prayer: 'Señor, gracias por este nuevo día. Ayúdame a empezar de nuevo contigo. Amén.',
    ),
    Devotional(
      reflection:
          'Los himnos sobre el cielo no sirven para olvidar la tierra, sino para vivir en ella con otra perspectiva. Lo que hoy pesa tiene fin, y lo que Dios promete no. Esa certeza da libertad para ser generoso y paciente. Canta uno de esos himnos y piensa en quienes ya partieron confiando en él.',
      prayer: 'Padre, pon en mí la mirada en lo eterno sin descuidar a quien tengo al lado. Amén.',
    ),
  ],
  'fortaleza': [
    Devotional(
      reflection:
          'Reconocer que no puedes más no es falta de fe. Dios muestra su poder justamente donde terminan tus fuerzas. No te exijas aparentar firmeza. Cuéntale qué parte del camino se te ha hecho demasiado pesada y pide ayuda para la jornada de hoy, no para todo el año. Mañana podrás pedir de nuevo.',
      prayer: 'Señor, soy débil; sé tú mi fuerza para este día. Amén.',
    ),
    Devotional(
      reflection:
          'El valor no es la ausencia de miedo, sino seguir haciendo lo correcto mientras se siente. Muchos siervos de Dios temblaron antes de obedecer. Lo que los sostuvo fue la promesa de su compañía. Identifica eso que has estado evitando por temor y da hoy el primer paso, orando antes de darlo.',
      prayer: 'Padre, dame valor para obedecerte aunque tenga miedo. Amén.',
    ),
    Devotional(
      reflection:
          'La perseverancia se compone de muchos días corrientes. Nadie corre toda la carrera de un solo salto. Lo que hoy parece pequeño, como orar un rato, cumplir una tarea o no rendirte ante una tentación, va formando firmeza. No te compares con quien parece ir delante. Mira a Cristo y avanza tu tramo.',
      prayer: 'Dios mío, ayúdame a no cansarme de hacer el bien. Amén.',
    ),
    Devotional(
      reflection:
          'Las pruebas no son agradables y no hace falta llamarlas buenas. Aun así, Dios puede producir en ellas paciencia y madurez que no crecen en la comodidad. Si atraviesas una ahora, no te aísles. Pide oración a la iglesia y permite que otros sostengan tus brazos cuando se cansen. No estás solo en esto.',
      prayer: 'Señor, forma en mí lo que quieras por medio de esta prueba y no me sueltes. Amén.',
    ),
    Devotional(
      reflection:
          'El trabajo de hoy puede parecer repetido y sin reconocimiento. Hazlo como para el Señor. Él ve el esfuerzo que nadie agradece, en la casa, en el empleo o en la obra de la iglesia. Esa mirada da fuerzas. Termina bien una tarea que has venido posponiendo y ofrécesela a Dios.',
      prayer: 'Padre, fortalece mis manos y que mi labor de hoy te honre. Amén.',
    ),
  ],
  'perdon': [
    Devotional(
      reflection:
          'Dios no perdona a medias ni guarda la falta para sacarla después. Cuando se la confiesas con sinceridad, puedes dejar de castigarte por ella. Si arrastras una culpa antigua, nómbrala hoy delante de él. Quizá tengas algo que reparar con otra persona: hazlo, y recibe la libertad que se te ofrece.',
      prayer: 'Señor, perdóname, límpiame y ayúdame a creer que me has perdonado. Amén.',
    ),
    Devotional(
      reflection:
          'Perdonar no es decir que la ofensa no importó. Es renunciar a cobrarla y entregar el juicio a Dios. A veces hay que repetir la decisión muchas veces, porque el recuerdo vuelve. Piensa en quién te cuesta perdonar y empieza orando por esa persona, aunque las palabras salgan con dificultad.',
      prayer: 'Padre, tú me has perdonado mucho. Ayúdame a soltar lo que me deben. Amén.',
    ),
    Devotional(
      reflection:
          'La gracia no se merece; por eso alcanza a cualquiera. Quita la soberbia de quien cree que no la necesita y la desesperación de quien piensa que ha caído demasiado. Recíbela hoy sin intentar pagarla. Luego mira con esa misma gracia a alguien que ha fallado y ofrécele una nueva oportunidad.',
      prayer: 'Dios mío, gracias por tu gracia. Que nunca la tenga en poco. Amén.',
    ),
    Devotional(
      reflection:
          'La humildad no consiste en despreciarse, sino en ocupar el lugar justo: el de alguien amado que todavía tiene mucho que aprender. Permite pedir disculpas sin excusas y aceptar una corrección sin resentimiento. Hoy, si te equivocas, reconócelo pronto. Esa sencillez abre puertas que el orgullo mantiene cerradas. Dios está cerca del humilde.',
      prayer: 'Señor, dame un corazón humilde y dispuesto a ser corregido. Amén.',
    ),
    Devotional(
      reflection:
          'Un corazón limpio no se consigue apretando los dientes; se le pide a Dios y se cuida. Aquello que miras, escuchas y repites va dejando huella. Revisa hoy qué está ocupando tus pensamientos. Quita algo que te esté dañando y pon en su lugar un canto o una lectura que te acerque a él.',
      prayer: 'Crea en mí, oh Dios, un corazón limpio y un espíritu recto. Amén.',
    ),
  ],
  'gratitud': [
    Devotional(
      reflection:
          'La gratitud no ignora lo que falta; simplemente no permite que tape lo que ya se ha recibido. Es fácil olvidar respuestas que en su momento parecían enormes. Recuerda hoy una oración contestada y da gracias otra vez por ella. Ese recuerdo sirve de apoyo para lo que todavía estás pidiendo.',
      prayer: 'Padre, gracias por tus beneficios. No permitas que los olvide. Amén.',
    ),
    Devotional(
      reflection:
          'Mira la obra de Dios a tu alrededor: la luz de la mañana, la lluvia, un árbol, la voz de alguien querido. Nada de eso lo fabricaste tú. La creación invita a detenerse y admirar a su autor. Sal un momento, mira con calma y convierte lo que veas en motivo de alabanza.',
      prayer: 'Creador mío, qué grandes son tus obras. Enséñame a cuidarlas y a alabarte por ellas. Amén.',
    ),
    Devotional(
      reflection:
          'Dar gracias también se hace hacia las personas. Detrás de tu vida hay quienes enseñaron, cuidaron y oraron por ti, y quizá nunca se lo dijiste. Escribe hoy a una de ellas con palabras concretas. Agradecer a quien Dios usó es una manera de agradecerle a él. No lo dejes para otro día.',
      prayer: 'Señor, gracias por las personas que pusiste en mi camino. Bendícelas. Amén.',
    ),
    Devotional(
      reflection:
          'En los días difíciles dar gracias parece imposible. No se trata de agradecer el mal, sino de reconocer que Dios sigue presente dentro de él. Busca una sola cosa, por pequeña que sea, y dila en voz alta. A menudo, después de la primera aparecen otras que no estabas viendo.',
      prayer: 'Dios mío, aun hoy quiero darte gracias, porque no me has dejado. Amén.',
    ),
    Devotional(
      reflection:
          'Todo lo bueno que administras llegó de alguna manera como regalo: el tiempo, la salud, las capacidades, el sustento. Quien lo reconoce comparte con más facilidad. Piensa en algo que puedas ofrecer hoy, sea dinero, una comida o una hora de atención, y entrégalo con alegría. Así la gratitud se vuelve visible.',
      prayer: 'Padre, que mi gratitud se convierta en generosidad. Amén.',
    ),
  ],
  'palabra': [
    Devotional(
      reflection:
          'Una lámpara no ilumina todo el recorrido, pero alcanza para el siguiente paso. La palabra de Dios suele guiar así: con luz suficiente para obedecer hoy. Lee despacio un pasaje corto y pregúntate qué te pide, qué te promete y qué te muestra de él. Lleva una sola respuesta contigo.',
      prayer: 'Señor, abre mis ojos para entender tu palabra y ponerla en práctica. Amén.',
    ),
    Devotional(
      reflection:
          'Escuchar mucho no siempre cambia la vida; practicar, sí. Es posible saber de memoria un texto y seguir igual. Elige una enseñanza que ya conoces bien, sobre el hablar, el perdonar o el compartir, y vívela hoy de forma concreta. Al final del día revisa con sinceridad cómo te fue.',
      prayer: 'Padre, hazme hacedor de tu palabra y no solamente oidor. Amén.',
    ),
    Devotional(
      reflection:
          'Antes de decidir conviene pedir sabiduría. Dios la da con generosidad a quien la pide, y con frecuencia llega por las Escrituras y por el consejo de creyentes maduros. No decidas hoy por impulso lo que puede pensarse. Ora, lee y consulta, y luego camina con tranquilidad. Él acompaña a quien busca hacer lo recto.',
      prayer: 'Dios mío, dame sabiduría para escoger lo que te agrada. Amén.',
    ),
    Devotional(
      reflection:
          'Lo que guardas en la memoria acude cuando no tienes el libro abierto. Una frase de la Biblia aprendida puede frenar una mala respuesta o levantar el ánimo en plena noche. Escoge hoy un versículo breve, repítelo varias veces y vuelve a él antes de dormir. Cantarlo ayuda a recordarlo.',
      prayer: 'Señor, que tu palabra viva en mi corazón y ordene mis pensamientos. Amén.',
    ),
    Devotional(
      reflection:
          'Hay muchas voces diciendo por dónde ir. No todas quieren tu bien. Dios muestra el camino a los humildes, a quienes están dispuestos a dejarse corregir. Pregunta con honestidad si el rumbo que llevas se parece al suyo. Si no, todavía es tiempo de volver. Él recibe con gusto a quien regresa.',
      prayer: 'Padre, muéstrame tu camino y dame docilidad para seguirlo. Amén.',
    ),
    Devotional(
      reflection:
          'Leer un pasaje completo ayuda a entender cada frase en su lugar. Un versículo suelto consuela, pero su contexto muestra quién habla, a quién y por qué. Hoy, si puedes, lee el capítulo entero del que tengas a mano. Anota una cosa que no habías visto y coméntala con otro creyente.',
      prayer: 'Padre, dame paciencia para leer con atención y entendimiento para comprender. Amén.',
    ),
    Devotional(
      reflection:
          'La verdad a veces consuela y a veces incomoda. Cuando una enseñanza señala algo que no quieres cambiar, la tentación es pasar la página. Quédate un momento más. Dios corrige porque ama. Pregunta qué paso concreto te está pidiendo y dalo hoy, sin esperar a sentirte completamente preparado. Dios te acompaña en ello.',
      prayer: 'Señor, habla aunque me incomode y ayúdame a obedecerte. Amén.',
    ),
    Devotional(
      reflection:
          'La sabiduría de Dios se nota en la forma de tratar a la gente: es pacífica, amable y dispuesta a escuchar. No consiste en ganar discusiones ni en citar más textos que otros. En tu próxima diferencia de opinión, habla con mansedumbre y procura entender antes de responder. Dios te acompaña en ello.',
      prayer: 'Dios mío, dame la sabiduría que viene de ti y no la que busca tener razón. Amén.',
    ),
    Devotional(
      reflection:
          'Las palabras que dices también dejan huella. Con ellas se levanta o se derriba, y cuesta mucho recoger lo que se ha soltado. Que lo aprendido en la Biblia se oiga en tu manera de hablar. Antes de opinar sobre alguien ausente, pregúntate si lo dirías estando presente. Dios te acompaña en ello.',
      prayer: 'Señor, pon guarda a mi boca y que mis palabras edifiquen. Amén.',
    ),
    Devotional(
      reflection:
          'Enseñar a otros comienza por compartir lo que a uno mismo le ha servido. No se necesita saberlo todo para decir con honestidad qué pasaje te sostuvo en un mal momento. Elige hoy uno que te haya ayudado y envíaselo a alguien, explicando en dos líneas por qué lo recuerdas.',
      prayer: 'Padre, que lo que me has enseñado sirva también a otros. Amén.',
    ),
  ],
  'oracion': [
    Devotional(
      reflection:
          'Orar no requiere palabras elegantes. Un hijo habla con su padre como sabe, y es escuchado. Puedes orar caminando, en silencio o con una sola frase. No esperes a tener el momento perfecto. Detente ahora un minuto, di lo que de verdad llevas dentro y queda atento antes de seguir.',
      prayer: 'Padre, aquí estoy. Recibe lo que no sé decir y enséñame a hablar contigo. Amén.',
    ),
    Devotional(
      reflection:
          'La oración no solo pide cosas; también forma a quien ora. Al presentar un deseo delante de Dios, a veces cambia la situación y a veces cambia el deseo. Lleva hoy tu petición con libertad y añade, como hizo Jesús, que se haga la voluntad del Padre. En esa confianza hay descanso.',
      prayer: 'Señor, escucha mi petición y ajusta mi corazón a tu voluntad. Amén.',
    ),
    Devotional(
      reflection:
          'Orar por otros ensancha la mirada. Mientras te ocupas de la necesidad ajena, la propia deja de llenarlo todo. Anota tres nombres: un enfermo, alguien alejado y una persona que te resulte difícil. Ora por cada uno sin prisa y, si es posible, haz saber a alguno que pensaste en él.',
      prayer: 'Dios mío, cuida a quienes hoy pongo delante de ti y muéstrame cómo ayudarlos. Amén.',
    ),
    Devotional(
      reflection:
          'Cuando parece que Dios calla, sigue valiendo la pena buscarlo. Muchas respuestas llegan más tarde o de otra forma. La constancia en la oración no convence a un Dios reacio; mantiene abierto tu corazón. Vuelve hoy sobre aquello por lo que dejaste de orar y preséntalo de nuevo. No estás hablando al vacío.',
      prayer: 'Padre, ayúdame a perseverar en oración sin desanimarme. Amén.',
    ),
    Devotional(
      reflection:
          'Buscar a Dios temprano cambia el tono del día, aunque sean pocos minutos. Antes del teléfono y de los pendientes, hay ocasión de saludarlo, agradecer y pedir dirección. Si la mañana ya pasó, cualquier hora sirve. Aparta ahora ese espacio y acompáñalo con un canto tranquilo. Notarás la diferencia. Él te escucha.',
      prayer: 'Señor, quiero buscarte primero. Dirige lo que resta de este día. Amén.',
    ),
  ],
  kGeneralTheme: [
    Devotional(
      reflection:
          'Unas pocas líneas leídas con atención pueden acompañar todo el día. Vuelve a leer el mensaje de hoy sin prisa. Fíjate en la palabra que más te llame la atención y pregúntate por qué. Llévala a Dios en oración y busca un momento, antes de dormir, para pensar cómo la viviste.',
      prayer: 'Señor, habla a mi vida hoy y dame un corazón dispuesto a escucharte. Amén.',
    ),
    Devotional(
      reflection:
          'Dios está presente en lo corriente: en la conversación del almuerzo, en el trayecto, en la tarea repetida. No hace falta esperar algo extraordinario para encontrarse con él. Vive este día prestando atención y, cuando descubras algo bueno, reconócelo con una breve acción de gracias. Así el día se llena de sentido.',
      prayer: 'Padre, ayúdame a notar tu presencia en lo sencillo de este día. Amén.',
    ),
    Devotional(
      reflection:
          'Lo que hoy lees puede ser justo lo que otra persona necesita oír. Antes de pasar a lo siguiente, piensa en alguien que esté atravesando un momento difícil. Envíale este mensaje o un canto con unas palabras tuyas. Un detalle breve, hecho a tiempo, puede sostener a quien no se atreve a pedir ayuda.',
      prayer: 'Señor, úsame hoy para animar a alguien. Amén.',
    ),
    Devotional(
      reflection:
          'Cada día trae decisiones pequeñas que van formando el carácter. Cómo respondes, en qué empleas el tiempo, qué dejas entrar en tu mente. Pide a Dios que dirija esas elecciones. Escoge hoy una en la que quieras honrarlo de manera especial y recuérdala cuando llegue el momento. Esa fidelidad también cuenta.',
      prayer: 'Dios mío, guía mis decisiones de hoy, las grandes y las pequeñas. Amén.',
    ),
    Devotional(
      reflection:
          'Haz una pausa. El ritmo del día empuja a leer y pasar enseguida a otra cosa. Guarda silencio un minuto, respira y recuerda que estás delante de Dios, que te conoce y te cuida. Después escucha el canto de hoy completo, permitiendo que sus palabras sean también las tuyas. Sigue tu día con calma.',
      prayer: 'Padre, aquieta mi corazón y recibe este momento que aparto para ti. Amén.',
    ),
  ],
};
