/// Contenido del «Mensaje de hoy» (Inicio y notificación diaria). Todo vive en
/// el dispositivo: no se pide nada al backend.
///
/// Versículos: Reina-Valera 1909 (dominio público). Se transcribieron con la
/// ortografía actual (la edición de 1909 acentúa «á», «é», «ó» sueltas) y, en
/// algunos casos, solo la parte central del versículo. REVISAR CADA TEXTO
/// CONTRA UNA EDICIÓN IMPRESA DE LA RVR1909 ANTES DE PUBLICAR.
///
/// Frases de ánimo: autoría propia de Acaplayer (`source` = «Acaplayer»).
///
/// `keywords`: 1–3 palabras en minúsculas y sin acentos; sirven para sugerir
/// una canción cuyo título, álbum o temas las contengan.
library;

class DailyMessage {
  final String text;
  final String source;
  final List<String> keywords;

  const DailyMessage(this.text, this.source, this.keywords);

  /// Las frases propias llevan la firma de la app; el resto son versículos.
  bool get isVerse => source != kOwnMessageSource;
}

const kOwnMessageSource = 'Acaplayer';

const List<DailyMessage> kDailyMessages = [
  // ── Versículos (RVR1909) ──────────────────────────────────────────────
  DailyMessage('Jehová es mi pastor; nada me faltará.', 'Salmos 23:1', ['pastor', 'confianza']),
  DailyMessage('Dios es nuestro amparo y fortaleza, nuestro pronto auxilio en las tribulaciones.', 'Salmos 46:1', ['fortaleza', 'refugio']),
  DailyMessage('Todo lo que respira alabe a JAH. Aleluya.', 'Salmos 150:6', ['alabanza', 'aleluya']),
  DailyMessage('Bendeciré a Jehová en todo tiempo; su alabanza será siempre en mi boca.', 'Salmos 34:1', ['alabanza', 'bendecire']),
  DailyMessage('Bendice, alma mía, a Jehová; y bendigan todas mis entrañas su santo nombre.', 'Salmos 103:1', ['alma', 'santo', 'nombre']),
  DailyMessage('Mi socorro viene de Jehová, que hizo los cielos y la tierra.', 'Salmos 121:2', ['socorro', 'cielo']),
  DailyMessage('Venid, celebremos alegremente a Jehová: cantemos con júbilo a la roca de nuestra salud.', 'Salmos 95:1', ['roca', 'cantar', 'jubilo']),
  DailyMessage('Cantad a Jehová canción nueva; cantad a Jehová, toda la tierra.', 'Salmos 96:1', ['cantad', 'cancion']),
  DailyMessage('Servid a Jehová con alegría: venid ante su acatamiento con regocijo.', 'Salmos 100:2', ['alegria', 'gozo']),
  DailyMessage('A Jehová cantaré en mi vida: a mi Dios salmearé mientras viviere.', 'Salmos 104:33', ['cantare', 'vida']),
  DailyMessage('Jehová es mi luz y mi salvación: ¿de quién temeré?', 'Salmos 27:1', ['luz', 'salvacion']),
  DailyMessage('Lámpara es a mis pies tu palabra, y lumbrera a mi camino.', 'Salmos 119:105', ['palabra', 'camino', 'luz']),
  DailyMessage('Encomienda a Jehová tu camino, y espera en él; y él hará.', 'Salmos 37:5', ['camino', 'confianza']),
  DailyMessage('Echa sobre Jehová tu carga, y él te sustentará.', 'Salmos 55:22', ['carga', 'descanso']),
  DailyMessage('Estad quietos, y conoced que yo soy Dios.', 'Salmos 46:10', ['quietud', 'paz']),
  DailyMessage('Alabad a Jehová, porque es bueno; porque para siempre es su misericordia.', 'Salmos 136:1', ['misericordia', 'alabad']),
  DailyMessage('Por la tarde durará el lloro, y a la mañana vendrá la alegría.', 'Salmos 30:5', ['alegria', 'manana']),
  DailyMessage('Él sana a los quebrantados de corazón, y liga sus heridas.', 'Salmos 147:3', ['corazon', 'consuelo']),
  DailyMessage('Cercano está Jehová a todos los que le invocan, a todos los que le invocan de veras.', 'Salmos 145:18', ['oracion', 'cerca']),
  DailyMessage('Jehová es mi fortaleza y mi escudo: en él esperó mi corazón, y fui ayudado; y con mi canción le alabaré.', 'Salmos 28:7', ['fortaleza', 'cancion']),
  DailyMessage('Puso luego en mi boca canción nueva, alabanza a nuestro Dios.', 'Salmos 40:3', ['cancion', 'alabanza']),
  DailyMessage('Porque mejor es tu misericordia que la vida: mis labios te alabarán.', 'Salmos 63:3', ['misericordia', 'alabare']),
  DailyMessage('Bueno es alabar a Jehová, y cantar salmos a tu nombre, oh Altísimo.', 'Salmos 92:1', ['alabar', 'altisimo']),
  DailyMessage('Desde el nacimiento del sol hasta donde se pone, sea alabado el nombre de Jehová.', 'Salmos 113:3', ['nombre', 'alabado']),
  DailyMessage('Te alabaré; porque formidables, maravillosas son tus obras.', 'Salmos 139:14', ['maravillosas', 'obras']),
  DailyMessage('El que habita al abrigo del Altísimo morará bajo la sombra del Omnipotente.', 'Salmos 91:1', ['altisimo', 'abrigo']),
  DailyMessage('En paz me acostaré, y asimismo dormiré; porque tú, Jehová, solo me harás estar confiado.', 'Salmos 4:8', ['paz', 'noche']),
  DailyMessage('Jehová dará fortaleza a su pueblo: Jehová bendecirá a su pueblo en paz.', 'Salmos 29:11', ['paz', 'pueblo']),
  DailyMessage('Me mostrarás la senda de la vida: hartura de alegrías hay con tu rostro.', 'Salmos 16:11', ['senda', 'vida']),
  DailyMessage('Este es el día que hizo Jehová: nos gozaremos y alegraremos en él.', 'Salmos 118:24', ['dia', 'gozo']),
  DailyMessage('Fíate de Jehová de todo tu corazón, y no estribes en tu prudencia.', 'Proverbios 3:5', ['confianza', 'corazon']),
  DailyMessage('Encomienda a Jehová tus obras, y tus pensamientos serán afirmados.', 'Proverbios 16:3', ['obras', 'confianza']),
  DailyMessage('Mira que te mando que te esfuerces y seas valiente: no temas ni desmayes, porque Jehová tu Dios será contigo.', 'Josué 1:9', ['valiente', 'fortaleza']),
  DailyMessage('Nuevas son cada mañana; grande es tu fidelidad.', 'Lamentaciones 3:23', ['fidelidad', 'manana']),
  DailyMessage('Jehová te bendiga, y te guarde: haga resplandecer Jehová su rostro sobre ti, y ponga en ti paz.', 'Números 6:24-26', ['bendicion', 'paz']),
  DailyMessage('Mas los que esperan a Jehová tendrán nuevas fuerzas; levantarán las alas como águilas.', 'Isaías 40:31', ['esperanza', 'fuerzas']),
  DailyMessage('Tú le guardarás en completa paz, cuyo pensamiento en ti persevera; porque en ti se ha confiado.', 'Isaías 26:3', ['paz', 'confianza']),
  DailyMessage('No temas, que yo soy contigo; no desmayes, que yo soy tu Dios que te esfuerzo: siempre te ayudaré.', 'Isaías 41:10', ['temor', 'ayuda']),
  DailyMessage('Venid a mí todos los que estáis trabajados y cargados, que yo os haré descansar.', 'Mateo 11:28', ['descanso', 'venid']),
  DailyMessage('Mas buscad primeramente el reino de Dios y su justicia, y todas estas cosas os serán añadidas.', 'Mateo 6:33', ['reino', 'justicia']),
  DailyMessage('Vosotros sois la luz del mundo.', 'Mateo 5:14', ['luz', 'mundo']),
  DailyMessage('Porque ninguna cosa es imposible para Dios.', 'Lucas 1:37', ['fe', 'poder']),
  DailyMessage('Porque de tal manera amó Dios al mundo, que haya dado a su Hijo unigénito, para que todo aquel que en él cree, no se pierda, mas tenga vida eterna.', 'Juan 3:16', ['amor', 'vida']),
  DailyMessage('La paz os dejo, mi paz os doy: no como el mundo la da, yo os la doy. No se turbe vuestro corazón, ni tenga miedo.', 'Juan 14:27', ['paz', 'corazon']),
  DailyMessage('Yo soy la luz del mundo: el que me sigue, no andará en tinieblas, mas tendrá la lumbre de la vida.', 'Juan 8:12', ['luz', 'vida']),
  DailyMessage('Yo soy el camino, y la verdad, y la vida.', 'Juan 14:6', ['camino', 'verdad']),
  DailyMessage('Este es mi mandamiento: que os améis los unos a los otros, como yo os he amado.', 'Juan 15:12', ['amor', 'amado']),
  DailyMessage('En el mundo tendréis aflicción: mas confiad, yo he vencido al mundo.', 'Juan 16:33', ['victoria', 'confianza']),
  DailyMessage('Mas a media noche, orando Pablo y Silas, cantaban himnos a Dios.', 'Hechos 16:25', ['himnos', 'noche']),
  DailyMessage('Y sabemos que a los que a Dios aman, todas las cosas les ayudan a bien.', 'Romanos 8:28', ['amor', 'bien']),
  DailyMessage('Si Dios por nosotros, ¿quién contra nosotros?', 'Romanos 8:31', ['victoria', 'fe']),
  DailyMessage('Gozosos en la esperanza; sufridos en la tribulación; constantes en la oración.', 'Romanos 12:12', ['esperanza', 'oracion']),
  DailyMessage('Y el Dios de esperanza os hinche de todo gozo y paz creyendo.', 'Romanos 15:13', ['esperanza', 'gozo', 'paz']),
  DailyMessage('Y ahora permanecen la fe, la esperanza y la caridad, estas tres: empero la mayor de ellas es la caridad.', '1 Corintios 13:13', ['fe', 'esperanza', 'amor']),
  DailyMessage('Si pues coméis, o bebéis, o hacéis otra cosa, hacedlo todo a gloria de Dios.', '1 Corintios 10:31', ['gloria']),
  DailyMessage('Bástate mi gracia; porque mi potencia en la flaqueza se perfecciona.', '2 Corintios 12:9', ['gracia']),
  DailyMessage('Porque por gracia sois salvos por la fe; y esto no de vosotros, pues es don de Dios.', 'Efesios 2:8', ['gracia', 'fe']),
  DailyMessage('Hablando entre vosotros con salmos, y himnos, y canciones espirituales, cantando y alabando al Señor en vuestros corazones.', 'Efesios 5:19', ['himnos', 'cantando', 'alabando']),
  DailyMessage('Gozaos en el Señor siempre: otra vez digo: que os gocéis.', 'Filipenses 4:4', ['gozo', 'senor']),
  DailyMessage('Y la paz de Dios, que sobrepuja todo entendimiento, guardará vuestros corazones.', 'Filipenses 4:7', ['paz', 'corazon']),
  DailyMessage('Todo lo puedo en Cristo que me fortalece.', 'Filipenses 4:13', ['cristo', 'fortaleza']),
  DailyMessage('La palabra de Cristo habite en vosotros en abundancia, con gracia cantando en vuestros corazones al Señor.', 'Colosenses 3:16', ['cristo', 'cantando', 'gracia']),
  DailyMessage('Dad gracias en todo; porque esta es la voluntad de Dios para con vosotros en Cristo Jesús.', '1 Tesalonicenses 5:18', ['gracias', 'gratitud']),
  DailyMessage('Es pues la fe la sustancia de las cosas que se esperan, la demostración de las cosas que no se ven.', 'Hebreos 11:1', ['fe', 'esperanza']),
  DailyMessage('Jesucristo es el mismo ayer, y hoy, y por los siglos.', 'Hebreos 13:8', ['cristo', 'siempre']),
  DailyMessage('Ofrezcamos por medio de él a Dios siempre sacrificio de alabanza, fruto de labios que confiesen a su nombre.', 'Hebreos 13:15', ['alabanza', 'nombre']),
  DailyMessage('¿Está alguno alegre? Cante salmos.', 'Santiago 5:13', ['cantar', 'alegria']),
  DailyMessage('Echando toda vuestra solicitud en él, porque él tiene cuidado de vosotros.', '1 Pedro 5:7', ['cuidado', 'confianza']),
  DailyMessage('Porque no nos ha dado Dios el espíritu de temor, sino el de fortaleza, y de amor, y de templanza.', '2 Timoteo 1:7', ['fortaleza', 'amor']),

  // ── Frases de ánimo (Acaplayer) ───────────────────────────────────────
  DailyMessage('Hoy también hay motivos para dar gracias. Empieza por uno.', kOwnMessageSource, ['gracias', 'gratitud']),
  DailyMessage('Una canción puede ser una oración: cántala despacio.', kOwnMessageSource, ['oracion', 'cancion']),
  DailyMessage('Las voces juntas suenan mejor. Busca a alguien con quien cantar hoy.', kOwnMessageSource, ['cantar', 'unidos']),
  DailyMessage('No necesitas instrumentos para alabar: basta un corazón dispuesto.', kOwnMessageSource, ['alabanza', 'corazon']),
  DailyMessage('Lo que hoy te pesa, entrégalo. No tienes que cargarlo solo.', kOwnMessageSource, ['carga', 'descanso']),
  DailyMessage('Haz una pausa, respira y escucha. La paz también se aprende.', kOwnMessageSource, ['paz']),
  DailyMessage('Cada mañana es una nueva oportunidad para empezar con gratitud.', kOwnMessageSource, ['manana', 'gratitud']),
  DailyMessage('La fe no quita el camino, pero alumbra cada paso.', kOwnMessageSource, ['fe', 'camino']),
  DailyMessage('Canta aunque la voz tiemble: lo que importa es a quién le cantas.', kOwnMessageSource, ['cantar', 'gloria']),
  DailyMessage('Un himno aprendido de niño puede sostenerte de adulto.', kOwnMessageSource, ['himno']),
  DailyMessage('La esperanza se nota más en los días grises.', kOwnMessageSource, ['esperanza']),
  DailyMessage('Hoy, una palabra amable puede ser el mejor sermón.', kOwnMessageSource, ['amor']),
  DailyMessage('Dios no se cansa de escucharte. Habla con él.', kOwnMessageSource, ['oracion']),
  DailyMessage('Lo sencillo también es sagrado: una voz, una letra, una melodía.', kOwnMessageSource, ['santo', 'cancion']),
  DailyMessage('Cuando no encuentres palabras, deja que un himno las diga por ti.', kOwnMessageSource, ['himno', 'oracion']),
  DailyMessage('Descansa: no todo depende de ti.', kOwnMessageSource, ['descanso', 'confianza']),
  DailyMessage('La gracia llega antes que el mérito. Recíbela.', kOwnMessageSource, ['gracia']),
  DailyMessage('Cantar juntos es una forma de decir: no estás solo.', kOwnMessageSource, ['unidos', 'cantar']),
  DailyMessage('Hoy elige la alegría, aunque sea en voz baja.', kOwnMessageSource, ['alegria', 'gozo']),
  DailyMessage('Que tu primera canción del día sea para dar gloria a Dios.', kOwnMessageSource, ['gloria', 'cancion']),
  DailyMessage('La fidelidad se construye en los días comunes.', kOwnMessageSource, ['fidelidad']),
  DailyMessage('Si hoy te falta fuerza, pide ayuda. Eso también es fe.', kOwnMessageSource, ['fortaleza', 'fe']),
  DailyMessage('Escucha la letra, no solo la melodía: ahí hay un mensaje para ti.', kOwnMessageSource, ['palabra']),
  DailyMessage('Perdonar libera más al que perdona.', kOwnMessageSource, ['perdon', 'amor']),
  DailyMessage('La luz más pequeña ya vence a la oscuridad.', kOwnMessageSource, ['luz']),
  DailyMessage('Hoy es buen día para volver a empezar.', kOwnMessageSource, ['dia', 'esperanza']),
  DailyMessage('Lo que siembras con amor no se pierde.', kOwnMessageSource, ['amor']),
  DailyMessage('El silencio también alaba cuando el corazón está en paz.', kOwnMessageSource, ['paz', 'alabanza']),
  DailyMessage('Agradece las voces que te enseñaron a cantar.', kOwnMessageSource, ['gratitud', 'cantar']),
  DailyMessage('Camina hoy con calma: vas acompañado.', kOwnMessageSource, ['camino', 'paz']),
];
