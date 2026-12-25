/// Devocionales del mensaje del día, indexados por la referencia (`source`) del
/// versículo. Reflexiones y oraciones de autoría propia de Acaplayer; REVISAR
/// ANTES DE PUBLICAR, igual que los versículos.
library;

/// Reflexión, oración y cantos sugeridos para un versículo.
class Devotional {
  final String reflection;
  final String prayer;

  /// Ids del catálogo, en orden de preferencia; puede ir vacío.
  final List<int> songIds;

  /// Palabras en minúsculas y sin acentos, además de las del mensaje.
  final List<String> keywords;

  const Devotional({required this.reflection, this.prayer = '', this.songIds = const [], this.keywords = const []});
}

const Map<String, Devotional> kDevotionals = {
  'Salmos 23:1': Devotional(
    reflection: 'David conoció el oficio de pastor antes de ser rey, y por eso sabía lo que decía. Una oveja no calcula el camino ni carga provisiones: confía en quien la cuida. Decir que nada te faltará no promete tener todo lo que deseas, sino que no quedarás sin cuidado. Piensa hoy en una necesidad que te inquieta y déjala en manos del Pastor. Luego canta sobre su guía.',
    prayer: 'Señor, tú eres mi pastor. Ayúdame a confiar en tu cuidado y a no vivir con temor de lo que falta.',
    keywords: ['guia', 'cuidado'],
  ),
  'Salmos 46:1': Devotional(
    reflection: 'Este salmo nace para cantarse cuando todo parece moverse. No dice que las tribulaciones no llegarán, sino que en medio de ellas hay un lugar firme. Un amparo sirve cuando hace mal tiempo, y el auxilio es pronto porque Dios no está lejos. Si hoy algo te sobrepasa, no esperes a resolverlo para acercarte a él. Busca un momento de silencio y canta acerca de su fortaleza.',
    prayer: 'Dios, sé mi refugio en lo que hoy no puedo sostener. Dame calma para descansar en tu fortaleza.',
    keywords: ['amparo', 'auxilio'],
  ),
  'Salmos 46:10': Devotional(
    reflection: 'En medio de un salmo que habla de montes que tiemblan y aguas que braman, llega una orden sencilla: estar quietos. La quietud no es pereza ni resignación; es dejar de actuar como si todo dependiera de ti. Conocer que él es Dios pide detenerse y prestar atención. Aparta hoy unos minutos sin pantalla ni prisa. Escucha un canto despacio y deja que la letra ordene tus pensamientos.',
    prayer: 'Señor, aquieta mi corazón. Quiero detenerme y reconocer que tú eres Dios y que no todo depende de mí.',
    keywords: ['quietud', 'silencio'],
  ),
  'Salmos 27:1': Devotional(
    reflection: 'David no escribe desde una vida sin enemigos; el salmo habla de peligros reales. Su respuesta al miedo no es negar la amenaza, sino recordar quién está con él. La luz permite ver el siguiente paso aunque el resto siga oscuro. Pregúntate qué temor ha ocupado más espacio esta semana y nómbralo delante de Dios. Después canta, aunque sea en voz baja, sobre su luz y su salvación.',
    prayer: 'Señor, tú eres mi luz. Alumbra lo que me asusta y ayúdame a caminar sin que el temor decida por mí.',
    keywords: ['refugio', 'temor'],
  ),
  'Salmos 119:105': Devotional(
    reflection: 'El salmo más largo vuelve una y otra vez sobre la palabra de Dios. La imagen es modesta: una lámpara de mano en la noche no ilumina todo el valle, solo lo suficiente para no tropezar. Así suele guiar la Escritura, paso a paso. Antes de decidir algo hoy, lee unas líneas con calma y pregunta qué alumbran. Un canto sobre la palabra puede ayudarte a recordarlas durante el día.',
    prayer: 'Dios, alumbra mi camino con tu palabra. Dame atención para leerla y disposición para seguirla.',
    keywords: ['biblia', 'guia'],
  ),
  'Salmos 121:2': Devotional(
    reflection: 'Este es un cántico de peregrinos que subían a Jerusalén por caminos de montaña, con sus riesgos. Al mirar los montes, el viajero recuerda que su ayuda no viene del paisaje, sino de quien lo hizo. El que formó los cielos y la tierra no es pequeño para tu problema. Si hoy necesitas apoyo, pídelo a Dios sin rodeos, y acepta también la mano de un hermano. Canta sobre el Creador que socorre.',
    prayer: 'Señor, mi socorro viene de ti. Acompáñame en el camino de hoy y enséñame a pedir ayuda.',
    keywords: ['ayuda', 'creador'],
  ),
  'Salmos 150:6': Devotional(
    reflection: 'El libro de los Salmos recorre quejas, preguntas, arrepentimiento y gratitud, y termina en alabanza. La invitación es amplia: todo lo que respira. No exige una voz afinada ni un día perfecto; basta el aliento que ya tienes. Alabar es devolver a Dios ese aliento con reconocimiento. Elige hoy un canto que conozcas bien y súmate con tu voz, sola o junto a otros. Fíjate en lo que dice cada línea.',
    prayer: 'Señor, mientras tenga aliento quiero alabarte. Recibe mi voz tal como está hoy.',
    keywords: ['alabar', 'voces'],
  ),
  'Salmos 34:1': Devotional(
    reflection: 'El encabezado de este salmo lo sitúa en un momento de huida y apuro para David. Aun así, decide bendecir a Dios en todo tiempo, no solo cuando las cosas salen bien. Es una decisión, más que un estado de ánimo. Puedes alabar con preguntas abiertas y con cansancio. Busca hoy un motivo concreto de gratitud, dilo en voz alta y acompáñalo con un canto. Repítelo cuando llegue la tarde.',
    prayer: 'Señor, quiero bendecirte en los días buenos y en los difíciles. Pon tu alabanza en mi boca.',
    keywords: ['alabar', 'gratitud'],
  ),
  'Salmos 103:1': Devotional(
    reflection: 'David habla aquí consigo mismo: le pide a su propia alma que bendiga a Dios. A veces el corazón está distraído o apagado y necesita que se le recuerde lo que ya sabe. Con todas tus entrañas significa sin reservar una parte. Haz hoy una lista breve de bienes recibidos, aunque parezcan pequeños. Después canta despacio, procurando que la mente y el sentimiento acompañen a la voz. No tengas prisa en terminar.',
    prayer: 'Alma mía, no olvides a tu Dios. Señor, despierta en mí una gratitud sincera por tu santo nombre.',
    keywords: ['bendice', 'gracias'],
  ),
  'Salmos 100:2': Devotional(
    reflection: 'Este breve salmo de alabanza llama a toda la tierra a acercarse a Dios, y une dos cosas que a veces separamos: servir y alegrarse. El servicio puede volverse carga cuando solo miramos la tarea. Mirar a quién servimos cambia el ánimo. Escoge hoy una labor sencilla, en casa, en el trabajo o en la iglesia, y hazla como quien se presenta ante Dios. Un canto alegre puede acompañarte mientras la realizas.',
    prayer: 'Señor, quiero servirte con alegría. Cambia mi queja en disposición para lo que hoy me toca hacer.',
    keywords: ['servir', 'gozo'],
  ),
  'Salmos 37:5': Devotional(
    reflection: 'El salmo responde a la inquietud de ver que a quienes obran mal parece irles bien. David aconseja no consumirse comparando, sino encomendar el camino a Dios. Encomendar es entregar la dirección, sin dejar de caminar. Esperar cuesta porque queremos ver resultados pronto. Piensa en un plan que te tiene ansioso, ponlo en oración y haz hoy la parte que sí te corresponde. Canta sobre la confianza mientras esperas.',
    prayer: 'Señor, pongo mi camino en tus manos. Dame paciencia para esperar y fidelidad para hacer mi parte.',
    keywords: ['entrega', 'esperar'],
  ),
  'Salmos 55:22': Devotional(
    reflection: 'David escribe este salmo dolido por la traición de alguien cercano. No finge que el golpe no pesa. Habla de una carga y de qué hacer con ella: echarla sobre Jehová. La promesa es que él te sustentará, aunque la situación tarde en cambiar. Hay cargas que conviene contar también a alguien de confianza. Di hoy en oración, con nombre, lo que te agobia, y escucha un canto que hable de descanso.',
    prayer: 'Señor, te entrego lo que me pesa. Sostenme y ayúdame a no volver a cargarlo solo.',
    keywords: ['carga', 'sustento'],
  ),
  'Salmos 91:1': Devotional(
    reflection: 'La imagen es la de quien encuentra sombra en una tierra de sol fuerte. Habitar no es pasar de visita cuando hay urgencia; es quedarse y hacer de la presencia de Dios un lugar conocido. Esa cercanía se cultiva en los días tranquilos, con oración, lectura y canto. No te libra de toda dificultad, pero sí te da dónde estar mientras pasa. Reserva hoy un momento fijo y vuelve a él mañana.',
    prayer: 'Altísimo, quiero vivir cerca de ti y no buscarte solo en el apuro. Cúbreme con tu sombra.',
    keywords: ['refugio', 'sombra'],
  ),
  'Salmos 4:8': Devotional(
    reflection: 'Este salmo suena a oración de final del día. David tiene motivos de preocupación, pero se acuesta en paz porque su seguridad no depende de tenerlo todo resuelto. Dormir es, en cierto modo, un acto de confianza: dejas de vigilar. Esta noche, antes de cerrar los ojos, repasa lo que quedó pendiente y entrégalo a Dios. Un canto suave puede ser lo último que escuches antes de descansar.',
    prayer: 'Señor, me acuesto confiando en ti. Guarda mi descanso y lo que hoy quedó sin terminar.',
    keywords: ['descanso', 'noche'],
  ),
  'Salmos 118:24': Devotional(
    reflection: 'Este salmo acompañaba la celebración de quienes entraban al templo para dar gracias. El motivo del gozo es lo que Dios ha hecho, no que la jornada venga sin problemas. Este día, con sus tareas y sus cansancios, también se recibe de su mano. Empieza por notar una cosa buena que normalmente pasas por alto. Compártela con alguien y canta con él, si puedes, para celebrar juntos.',
    prayer: 'Gracias, Señor, por este día. Ayúdame a recibirlo con gozo y a usarlo bien.',
    keywords: ['gozo', 'hoy'],
  ),
  'Salmos 51:10': Devotional(
    reflection: 'David ora así después de su pecado, cuando ya no puede esconderlo. No pide solo que se borren las consecuencias, sino un corazón distinto. Reconoce que el cambio que necesita es obra de Dios y no un simple propósito. Si hay algo que has venido justificando, este es un buen momento para llamarlo por su nombre. Ora sin adornos y deja que un canto de humildad acompañe tu petición.',
    prayer: 'Oh Dios, limpia mi corazón y renueva mi espíritu. Reconozco mi falta y quiero cambiar.',
    keywords: ['perdon', 'limpio'],
  ),
  'Salmos 30:5': Devotional(
    reflection: 'El salmo agradece una liberación después de un tiempo amargo. La noche del llanto es real y no se apura con frases hechas, pero no tiene la última palabra. La mañana llega a su tiempo, que no siempre es el nuestro. Si hoy estás en la tarde, permite que alguien te acompañe. Si ya amaneció para ti, acompaña a otro. Un canto de esperanza sirve para ambos momentos.',
    prayer: 'Señor, sostenme mientras dura el llanto y enséñame a esperar la alegría que viene de ti.',
    keywords: ['consuelo', 'esperanza'],
  ),
  'Salmos 147:3': Devotional(
    reflection: 'El salmo presenta juntas dos grandezas de Dios: cuenta las estrellas y atiende a quien tiene el corazón roto. Su poder no lo vuelve distante. Ligar una herida es un trabajo cercano y paciente, y la sanidad suele ir despacio. No tienes que aparentar que ya estás bien. Cuéntale a Dios qué te duele, busca compañía fiel y escucha un canto que consuele, sin obligarte a sentir nada de inmediato.',
    prayer: 'Señor, tú conoces mis heridas. Acércate, venda lo que está roto y dame paciencia para sanar.',
    keywords: ['sanidad', 'heridas'],
  ),
  'Salmos 40:3': Devotional(
    reflection: 'David recuerda haber esperado con paciencia hasta que Dios lo sacó de un lugar del que no podía salir solo. Después vino la canción nueva. La alabanza responde a algo vivido, y otros la escuchan. Piensa en una ayuda que hayas recibido y que casi has olvidado. Cuéntala brevemente a alguien y canta después. Puede ser un canto conocido que hoy suene distinto porque sabes por qué lo cantas.',
    prayer: 'Dios mío, pon en mi boca una alabanza sincera por lo que has hecho conmigo.',
    keywords: ['nueva', 'cantar'],
  ),
  'Proverbios 3:5': Devotional(
    reflection: 'El consejo de un padre a su hijo no desprecia la inteligencia; advierte contra apoyarse solo en ella. Nuestra prudencia ve una parte y suele llenar el resto con suposiciones o temores. Fiarse de todo corazón es consultar a Dios antes, y no solo cuando el plan falló. Ante la decisión que tengas pendiente, ora, revisa lo que enseña la Escritura y pide consejo sensato. Canta sobre la confianza mientras disciernes.',
    prayer: 'Señor, quiero fiarme de ti más que de mis cálculos. Guía las decisiones que tengo delante.',
    keywords: ['fiarse', 'guia'],
  ),
  'Josué 1:9': Devotional(
    reflection: 'Moisés había muerto y Josué debía guiar al pueblo a cruzar hacia una tierra por conquistar. Dios no le promete una tarea fácil; le promete su compañía. La valentía que se pide no es ausencia de miedo, sino avanzar aun con él. Identifica un paso que has pospuesto por temor, como una conversación o una responsabilidad nueva, y da hoy el primero. Un canto firme puede animarte antes de hacerlo.',
    prayer: 'Dios mío, hazme valiente para lo que me pides. Que recuerde que vas conmigo en cada paso.',
    keywords: ['animo', 'valor'],
  ),
  'Lamentaciones 3:23': Devotional(
    reflection: 'Estas palabras aparecen en un libro escrito entre las ruinas de Jerusalén. En medio del lamento, el autor trae a la memoria algo que le devuelve la esperanza: cada mañana hay misericordia nueva. No es optimismo ligero; es recordar la fidelidad de Dios cuando cuesta verla. No necesitas arrastrar hoy todo lo de ayer. Empieza la jornada con una frase de gratitud y un canto sobre la fidelidad del Señor.',
    prayer: 'Señor, grande es tu fidelidad. Gracias por la misericordia de esta mañana; ayúdame a empezar de nuevo.',
    keywords: ['fidelidad', 'misericordia'],
  ),
  'Números 6:24-26': Devotional(
    reflection: 'Es la bendición que los sacerdotes debían pronunciar sobre el pueblo de Israel. Pide cuidado, favor y paz, y todo procede de Dios. Un rostro que resplandece es el de quien mira con agrado. Es bueno recibir estas palabras y también desear el bien a otros con sinceridad. Piensa en una persona que necesite ánimo, ora por ella con nombre y, si puedes, envíale un canto que la acompañe.',
    prayer: 'Señor, bendice y guarda a los míos. Pon tu paz en nosotros y hazme portador de bien.',
    keywords: ['bendecir', 'guarde'],
  ),
  'Isaías 9:6': Devotional(
    reflection: 'El profeta anuncia luz a un pueblo que andaba en oscuridad, y la anuncia en forma de un niño. Los nombres que recibe dicen mucho: consejero, fuerte, príncipe de paz. Los cristianos reconocemos en estas palabras a Cristo. Elige uno de esos nombres y piensa qué significa para tu situación presente. Quizá necesites consejo, o fuerza, o paz. Canta a quien lleva esos nombres y habla con él.',
    prayer: 'Señor Jesús, sé mi consejero y mi paz. Gobierna mi corazón y mis decisiones.',
    keywords: ['nacimiento', 'principe'],
  ),
  'Isaías 40:31': Devotional(
    reflection: 'Isaías habla a gente cansada que pensaba que Dios se había olvidado de su situación. La respuesta es que él no desfallece y da fuerzas al que ya no tiene. Esperar en Jehová no es quedarse inmóvil, sino contar con él mientras se sigue adelante. A veces se vuela, a veces solo se camina sin caer. Reconoce tu cansancio, descansa lo que haga falta y canta sobre la esperanza.',
    prayer: 'Señor, estoy cansado y espero en ti. Renueva mis fuerzas para seguir sin desmayar.',
    keywords: ['aguilas', 'aliento'],
  ),
  'Isaías 41:10': Devotional(
    reflection: 'Dios dirige estas palabras a su pueblo, que se sentía débil frente a naciones poderosas. La razón para no temer no es que el pueblo sea fuerte, sino que Dios está con él. Desmayar es rendirse por dentro antes de tiempo. Cuando llegue hoy la preocupación, repite despacio la promesa de su presencia. Si conoces a alguien desanimado, acércate. Cantar juntos también recuerda que no estás solo.',
    prayer: 'Dios mío, tú estás conmigo. Esfuérzame hoy y quita el temor que me paraliza.',
    keywords: ['ayuda', 'temor'],
  ),
  'Isaías 26:3': Devotional(
    reflection: 'Este versículo forma parte de un canto de confianza. La paz completa se relaciona con un pensamiento que persevera en Dios. La mente tiende a volver una y otra vez sobre lo que preocupa; perseverar es traerla de regreso, con paciencia, cuantas veces haga falta. Un canto aprendido de memoria ayuda mucho en esto. Elige uno hoy y deja que su letra ocupe el lugar de la idea que te inquieta.',
    prayer: 'Señor, fija mi pensamiento en ti. Cuando me disperse, tráeme de vuelta y guárdame en tu paz.',
    keywords: ['paz', 'pensamiento'],
  ),
  'Jeremías 29:11': Devotional(
    reflection: 'Jeremías escribe estas palabras en una carta a los desterrados en Babilonia. La espera sería larga, y mientras tanto debían vivir, trabajar y orar. Los pensamientos de paz no significaban un regreso inmediato, sino que Dios no los había desechado. Cuando tu situación se alargue, evita concluir que todo está perdido. Atiende con fidelidad lo que hoy tienes delante y canta con esperanza acerca de lo que Dios cuida.',
    prayer: 'Señor, confío en que tus pensamientos hacia los tuyos son de paz. Ayúdame a vivir fielmente mientras espero.',
    keywords: ['futuro', 'esperanza'],
  ),
  'Mateo 11:28': Devotional(
    reflection: 'Jesús habla a personas agobiadas, también por exigencias religiosas que no podían llevar. Su invitación no empieza pidiendo méritos, sino acercamiento: venid a mí. El descanso que ofrece alcanza más que el sueño; toca la conciencia y el ánimo. Puedes llegar como estás, con prisa y con dudas. Detente unos minutos, dile qué carga llevas y escucha un canto de invitación sin intentar hacer otra cosa a la vez.',
    prayer: 'Señor Jesús, vengo a ti cansado. Dame tu descanso y enséñame a aprender de ti.',
    keywords: ['descansar', 'venid'],
  ),
  'Mateo 6:33': Devotional(
    reflection: 'En el sermón del monte, Jesús habla de la angustia por la comida y el vestido. No dice que esas cosas no importen; dice que hay un orden. Cuando lo primero es el reino de Dios, las demás necesidades dejan de gobernar el corazón. Mira cómo repartiste tu atención esta semana. Haz un cambio pequeño y concreto, como comenzar el día con oración y un canto antes de revisar pendientes.',
    prayer: 'Padre, quiero buscar primero tu reino. Ordena mis prioridades y calma mi afán por lo demás.',
    keywords: ['primero', 'reino'],
  ),
  'Mateo 5:14': Devotional(
    reflection: 'Jesús dirige estas palabras a sus discípulos, gente corriente sentada a escucharlo. No les pide llamar la atención sobre sí mismos, sino vivir de manera que se note de quién son. Una luz sirve a los demás para ver. Hoy puede ser tan sencillo como decir la verdad, tratar con paciencia o ayudar sin anunciarlo. Canta recordando que la luz que compartes la has recibido.',
    prayer: 'Señor, que mi conducta alumbre a otros y los lleve a mirarte a ti, no a mí.',
    keywords: ['lumbrera', 'testimonio'],
  ),
  'Juan 3:16': Devotional(
    reflection: 'Jesús conversa de noche con Nicodemo, un maestro que buscaba entender. La respuesta va al centro del evangelio: el amor de Dios se muestra en lo que da. No se dirige solo a quienes parecen merecerlo, sino al mundo, y pide creer en el Hijo. Aunque conozcas estas palabras de memoria, léelas hoy despacio y piensa en lo que costaron. Responde con gratitud y con un canto sobre ese amor.',
    prayer: 'Padre, gracias por dar a tu Hijo. Quiero creer en él y vivir agradecido por tu amor.',
    keywords: ['salvacion', 'amor'],
  ),
  'Juan 14:27': Devotional(
    reflection: 'La noche antes de la cruz, Jesús consuela a sus discípulos, que no entienden lo que viene. La paz que les deja no depende de que las circunstancias se calmen, porque pronto serían muy duras. Por eso se distingue de la que ofrece el mundo, que se va con la primera mala noticia. Ante lo que hoy turba tu corazón, pide esa paz y vuelve a un canto que la recuerde.',
    prayer: 'Señor Jesús, dame tu paz. Que mi corazón no se turbe ni se deje gobernar por el miedo.',
    keywords: ['paz', 'consuelo'],
  ),
  'Juan 8:12': Devotional(
    reflection: 'Jesús dice esto en el templo, ante quienes discuten su autoridad. No ofrece una luz para contemplar de lejos; la promesa va unida a seguirlo. Quien camina detrás de él no queda a merced de las tinieblas. Seguir es cosa de todos los días y se nota en decisiones concretas. Pregúntate si hay un rincón de tu vida que prefieres mantener a oscuras y acércalo a él. Canta mientras lo haces.',
    prayer: 'Señor Jesús, quiero seguirte. Alumbra lo que escondo y sácame de la oscuridad.',
    keywords: ['luz', 'seguir'],
  ),
  'Juan 14:6': Devotional(
    reflection: 'Tomás acaba de confesar que no sabe a dónde va Jesús ni cómo llegar. La respuesta no es un mapa, sino una persona. Él mismo es el camino al Padre, la verdad en la que se puede confiar y la vida que se recibe. Cuando no sepas qué sigue, empieza por permanecer con él y atender su enseñanza. Haz tuya la pregunta sincera de Tomás en oración y canta acerca de Cristo.',
    prayer: 'Señor, tú eres el camino, la verdad y la vida. Cuando no entienda, mantenme contigo.',
    keywords: ['camino', 'cristo'],
  ),
  'Romanos 8:28': Devotional(
    reflection: 'Pablo escribe esto en un capítulo que habla abiertamente de sufrimiento, debilidad y espera. No afirma que todo lo que ocurre sea bueno, sino que Dios obra para bien de los que le aman, también a través de lo que duele. A menudo ese bien no se ve de inmediato. No uses estas palabras para callar el dolor de otro. Úsalas para sostener tu confianza y acompañar con paciencia, quizá con un canto.',
    prayer: 'Señor, te amo y quiero confiar en tu obra, también en lo que hoy no comprendo.',
    keywords: ['proposito', 'confianza'],
  ),
  'Romanos 12:12': Devotional(
    reflection: 'Entre muchos consejos breves para la vida de la iglesia, Pablo une tres actitudes. La esperanza da gozo aunque el presente no lo dé; la paciencia sostiene en la tribulación; la oración constante mantiene vivas a las otras dos. Ninguna se logra de una vez. Escoge la que hoy tienes más débil y practícala con un gesto concreto. Poner un canto a una hora fija puede recordarte que debes orar.',
    prayer: 'Señor, dame gozo en la esperanza, paciencia en la prueba y constancia para orar.',
    keywords: ['constancia', 'oracion'],
  ),
  '2 Corintios 12:9': Devotional(
    reflection: 'Pablo había pedido varias veces que se le quitara un aguijón que lo afligía. La respuesta no fue quitarlo, sino asegurarle que la gracia bastaba. La flaqueza que quisiéramos ocultar puede ser el lugar donde se vea que la fuerza viene de Dios. Esto no impide buscar ayuda ni remedio. Admite hoy una limitación sin avergonzarte, pide su gracia y canta, aun con voz débil.',
    prayer: 'Señor, mi debilidad es real. Que tu gracia me baste y tu poder se muestre en ella.',
    keywords: ['flaqueza', 'poder'],
  ),
  'Efesios 5:19': Devotional(
    reflection: 'Pablo describe cómo se edifica una iglesia: hablando unos con otros con salmos, himnos y canciones espirituales. El canto tiene dos direcciones a la vez, hacia los hermanos y hacia el Señor. Y la alabanza al Señor sucede en el corazón. No basta que suene bien. En la próxima reunión, o ahora mismo, atiende a lo que dice la letra y piensa a quién puede animar que tú la cantes.',
    prayer: 'Señor, que mi canto salga del corazón, te honre y anime a quienes cantan conmigo.',
    keywords: ['salmos', 'himnos'],
  ),
  'Filipenses 4:6': Devotional(
    reflection: 'Pablo escribe desde la prisión, con motivos de sobra para inquietarse. Propone hacer con cada preocupación algo definido: presentarla a Dios en oración y ruego, con acción de gracias. La gratitud no niega el problema; recuerda que ya has sido atendido otras veces. Toma papel, escribe lo que te preocupa y conviértelo en peticiones, una por una. Añade un motivo de gracias a cada una y termina cantando.',
    prayer: 'Padre, te presento mis preocupaciones. Gracias por escucharme; ayúdame a soltar el afán.',
    keywords: ['peticiones', 'gracias'],
  ),
  'Filipenses 4:13': Devotional(
    reflection: 'Estas palabras cierran un pasaje sobre aprender a vivir con abundancia y con escasez. Pablo no promete lograr cualquier meta, sino poder atravesar cualquier condición apoyado en Cristo. Es una fuerza para permanecer fiel, tanto cuando falta como cuando sobra. Piensa en la circunstancia que hoy te resulta difícil aceptar y pide fortaleza para vivirla bien, no solo para salir de ella. Canta sobre quien te sostiene.',
    prayer: 'Señor, fortaléceme para ser fiel en la escasez y en la abundancia. En ti me apoyo.',
    keywords: ['fuerza', 'contentamiento'],
  ),
  'Colosenses 3:16': Devotional(
    reflection: 'Pablo desea que la palabra de Cristo no sea una visita ocasional, sino que habite en la comunidad con abundancia. Enseñar, animar y cantar van unidos en este pasaje. Lo que se canta muchas veces se queda, y vuelve a la memoria cuando se necesita. Por eso importa elegir bien la letra. Escucha hoy un canto con atención, anota la frase que más te enseñe y compártela con alguien.',
    prayer: 'Señor, que tu palabra habite en mí y que mi canto nazca de un corazón agradecido.',
    keywords: ['palabra', 'cantar'],
  ),
  'Hebreos 11:1': Devotional(
    reflection: 'El capítulo que sigue presenta a hombres y mujeres que actuaron confiando en lo que Dios había dicho, aunque aún no lo veían. La fe no es imaginar lo que uno quiere; descansa en la palabra de quien promete. Por eso mueve a obedecer antes de tener todas las respuestas. Recuerda una promesa de la Escritura que te cueste creer hoy y da un paso coherente con ella. Canta sobre la fe.',
    prayer: 'Señor, aumenta mi fe. Que confíe en lo que has prometido aunque todavía no lo vea.',
    keywords: ['fe', 'promesa'],
  ),
  'Hebreos 13:15': Devotional(
    reflection: 'La carta a los Hebreos habla mucho de sacrificios y enseña que Cristo ofreció el suyo una vez. Lo que ahora ofrecemos por medio de él es alabanza, fruto de labios que confiesan su nombre. Se llama sacrificio porque a veces cuesta: cuando no hay ganas o el día pesa. Y se pide que sea siempre. Ofrece hoy un canto completo, sin interrumpirlo, como algo que entregas a Dios.',
    prayer: 'Señor, por medio de Cristo te ofrezco mi alabanza. Que mis labios confiesen tu nombre siempre.',
    keywords: ['labios', 'sacrificio'],
  ),
  '1 Pedro 5:7': Devotional(
    reflection: 'Pedro escribe a creyentes dispersos que sufrían por su fe. La invitación a echar la ansiedad sobre Dios viene con una razón: él tiene cuidado de vosotros. No se entrega una carga a quien no le importa. Echarla es un acto que quizá debas repetir varias veces en el día, y eso está bien. Cada vez que vuelva la inquietud, menciónala en oración y tararea un canto de confianza.',
    prayer: 'Padre, tú cuidas de mí. Recibe mi ansiedad y ayúdame a dejarla contigo.',
    keywords: ['ansiedad', 'cuidado'],
  ),
  'Santiago 5:13': Devotional(
    reflection: 'Santiago responde con sencillez a dos estados del ánimo: al afligido le aconseja orar y al alegre, cantar. En ambos casos la vida se dirige a Dios. A veces la alegría pasa sin que demos gracias, porque solo lo buscamos en la necesidad. Si hoy tienes motivo de contento, no lo dejes pasar: nómbralo y canta. Si estás afligido, ora primero, y deja que un canto te acompañe.',
    prayer: 'Señor, quiero acudir a ti en la pena y en la alegría. Recibe hoy mi canto.',
    keywords: ['alegre', 'salmos'],
  ),
  '1 Tesalonicenses 5:18': Devotional(
    reflection: 'Cerca del final de su carta, Pablo reúne instrucciones breves para una iglesia joven que conocía la oposición. Pide dar gracias en todo, que no es lo mismo que dar gracias por todo mal. En cualquier situación queda algo de la bondad de Dios que reconocer. Antes de que termine el día, menciona tres cosas concretas por las que puedes agradecer, incluida alguna pequeña, y súmales un canto.',
    prayer: 'Padre, gracias. Enséñame a reconocer tu bondad en todo, también en los días difíciles.',
    keywords: ['agradecer', 'gratitud'],
  ),
};
