/// Contenido de la «Guía de novedades»: un recorrido por las funciones de la
/// versión con los pasos exactos para llegar a cada una. Se muestra una vez
/// tras actualizar y queda disponible en Ajustes › Acerca de.
library;

import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Versión que describe la guía. Al cambiarla, la guía vuelve a mostrarse
/// una vez a quien actualice.
const kFeatureTourVersion = '4.10.0';

/// Clave de preferencias: última versión cuya guía se dio por vista.
const kFeatureTourSeen = 'featureTourSeen';

/// Acción directa opcional al final de una parada («Abrir ahora»).
enum TourAction {
  none,
  stats,
  equalizer,
  savedMessages,
  devotional,
  rehearsalSettings,
  homeSettings,
  appearanceSettings,
  coffee,
}

class TourStop {
  final IconData icon;

  /// Color propio de la parada: panel, pasos, puntos y botones.
  final Color color;
  final String title;
  final String body;

  /// Pasos para llegar, en orden; se numeran en pantalla.
  final List<String> steps;
  final TourAction action;

  /// Si la función existe también en la web.
  final bool web;

  /// Texto y pasos para la web cuando los normales nombran algo que allí no
  /// existe (widget, notificación, descargas, archivos locales, estados).
  final String? webBody;
  final List<String>? webSteps;

  const TourStop({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    required this.steps,
    this.action = TourAction.none,
    this.web = true,
    this.webBody,
    this.webSteps,
  });

  /// La parada tal como se muestra en la web.
  TourStop forWeb() => webBody == null && webSteps == null
      ? this
      : TourStop(
          icon: icon,
          color: color,
          title: title,
          body: webBody ?? body,
          steps: webSteps ?? steps,
          action: action,
        );
}

/// Paradas que se muestran: en web solo las de funciones que existen allí,
/// con su texto de web.
List<TourStop> tourStopsFor(List<TourStop> stops, {required bool web}) =>
    web ? [for (final s in stops) if (s.web) s.forWeb()] : stops;

// Colores de los iconos de Ajustes (`LeadIcon`), para que cada tema se reconozca.
const _teal = Color(0xFF00897B);
const _blue = Color(0xFF42A5F5);
const _violet = Color(0xFF7E57C2);
const _amber = Color(0xFFFFA726);
const _coral = Color(0xFFEF5350);
const _indigo = Color(0xFF5C6BC0);
const _copper = Color(0xFFE08A3C);

// Las rutas empiezan en la pestaña General, que es donde está Ajustes.
const List<TourStop> kFeatureTour = [
  TourStop(
    icon: Icons.graphic_eq,
    color: _violet,
    title: 'Herramientas de ensayo',
    web: false,
    body: 'Metrónomo, nota de referencia y monitor vocal, a un toque desde «Ensayo» y desde «Práctica coral».',
    steps: [
      'En «Ensayo» o en «Práctica coral», busca la fila «Herramientas».',
      '«Metrónomo» marca el pulso de 40 a 208 BPM; «Nota de referencia» te da el tono.',
      '«Monitor vocal» muestra la nota que cantas y cuánto te desvías. Tu voz no se graba ni se envía.',
      'En «Datos musicales» de un canto anotas tonalidad, compás, tempo y la nota de cada voz.',
      'Para volver al modo normal, toca «Salir» en «Ensayo».',
    ],
    action: TourAction.rehearsalSettings,
  ),
  TourStop(
    icon: Icons.blur_on,
    color: AppPalette.accent,
    title: 'Nuevo estilo: Vidrio',
    body: 'Paneles translúcidos y luz de color según la portada que suena. Tú eliges: Clásico o Vidrio.',
    steps: [
      'En la pestaña General: Ajustes › Apariencia.',
      'En «Estilo» elige «Vidrio» o vuelve a «Clásico» cuando quieras.',
      'En «Portada del reproductor» elige «Inmersiva» o «En cuadro».',
      'En teléfonos de gama baja el vidrio se muestra sin desenfoque.',
    ],
    action: TourAction.appearanceSettings,
  ),
  TourStop(
    icon: Icons.local_fire_department_outlined,
    color: _coral,
    title: 'Tu racha',
    body: 'Cuenta los días seguidos en que escuchas al menos un canto, para que no se te pase ninguno. '
        'La ves en Inicio, en Estadísticas y en el widget.',
    steps: [
      'En Inicio, bajo el «Mensaje de hoy», la tarjeta «Tu racha» muestra tus días seguidos, tu mejor racha y la semana en curso.',
      'Un canto cuenta a partir de 30 segundos (o la mitad si es muy corto); la racha se mantiene hasta medianoche.',
      'Toca la tarjeta para abrir Estadísticas: un calendario de las últimas cinco semanas marca los días en que escuchaste.',
      'En el widget de la pantalla de inicio, un chip con llama muestra tu racha y cambia solo a medianoche.',
    ],
    webBody: 'Cuenta los días seguidos en que escuchas al menos un canto, para que no se te pase ninguno. '
        'La ves en Inicio y en Estadísticas.',
    webSteps: [
      'En Inicio, bajo el «Mensaje de hoy», la tarjeta «Tu racha» muestra tus días seguidos, tu mejor racha y la semana en curso.',
      'Un canto cuenta a partir de 30 segundos (o la mitad si es muy corto); la racha se mantiene hasta medianoche.',
      'Toca la tarjeta para abrir Estadísticas: un calendario de las últimas cinco semanas marca los días en que escuchaste.',
    ],
    action: TourAction.stats,
  ),
  TourStop(
    icon: Icons.tablet_mac_outlined,
    color: _indigo,
    title: 'En iPad y tablets',
    body: 'Acaplayer aprovecha la pantalla grande: navegación lateral, listas con su detalle al lado y el reproductor con paneles.',
    steps: [
      'En tablet la navegación pasa a un riel lateral; en pantallas anchas, a una barra lateral con buscador.',
      'En Biblioteca apaisada, la lista queda a la izquierda y el álbum o artista se abre al lado sin cambiar de pantalla.',
      'En el reproductor apaisado, un panel lateral muestra Letra, Cola y Mis notas junto a la portada.',
    ],
  ),
  TourStop(
    icon: Icons.menu_book_outlined,
    color: _amber,
    title: 'Devocional musical',
    body: 'El «Mensaje de hoy» abre un devocional completo: versículo, una reflexión y una oración breves cada día, '
        'y el canto del día elegido para ese pasaje. Funciona sin conexión.',
    steps: [
      'En Inicio, toca la tarjeta «Mensaje de hoy» o «Leer devocional ›» (también desde la notificación diaria).',
      'Arriba hay una tira con los últimos 7 días; toca uno para leerlo.',
      'Desde el devocional reproduces el canto, lo guardas con el marcador o lo compartes.',
      '«Como estado» crea una imagen o un vídeo con el versículo y el canto, con la plantilla «Devocional».',
      '«Mis devocionales» (antes «Guardados») agrupa los que guardaste por mes.',
    ],
    webBody: 'El «Mensaje de hoy» abre un devocional completo: versículo, una reflexión y una oración breves cada día, '
        'y el canto del día elegido para ese pasaje.',
    webSteps: [
      'En Inicio, toca la tarjeta «Mensaje de hoy» o «Leer devocional ›».',
      'Arriba hay una tira con los últimos 7 días; toca uno para leerlo.',
      'Desde el devocional reproduces el canto, lo guardas con el marcador o lo compartes.',
      '«Mis devocionales» (antes «Guardados») agrupa los que guardaste por mes.',
    ],
    action: TourAction.devotional,
  ),
  TourStop(
    icon: Icons.mic,
    color: _teal,
    title: 'Modo ensayo',
    web: false,
    body: 'Pensado para coros, cuartetos y agrupaciones: escucha todas las voces de un canto a la vez y practica la tuya.',
    steps: [
      'En la pestaña General: Ajustes › Modo ensayo, y activa el interruptor. La pestaña Inicio pasa a llamarse «Ensayo».',
      'En «Ensayo» abre un canto y toca «Descargar todas las voces» para poder mezclarlas.',
      'En la mezcla elige «Todas», «Mi voz» o «Sin mi voz», o cambia el volumen, deja sola o silencia cada voz.',
      'El icono «Planes» de «Ensayo» organiza los cantos por ensayar; tu progreso se guarda por canto y voz.',
      'En Listas armas repertorios para compartir por enlace, y desde la práctica agregas la partitura.',
    ],
    action: TourAction.rehearsalSettings,
  ),
  TourStop(
    icon: Icons.auto_awesome_motion,
    color: AppPalette.accent,
    title: 'Compartir como estado',
    web: false,
    body: 'Crea una imagen o un vídeo vertical con el canto, listo para tus estados de WhatsApp, Instagram o Facebook.',
    steps: [
      'Mantén pulsada una canción y elige «Compartir como estado», o en el reproductor toca Compartir › «Como estado».',
      'Elige el estilo: Oscuro, Claro, Con letra o Devocional (el versículo y el canto del día); con letra puedes escoger qué bloque aparece.',
      'Activa «Con el audio (20 s)» y desliza la onda para elegir el fragmento.',
      'En el vídeo, la portada puede ir en Acercar, Girar o Fija, y la mascota en la esquina que quieras.',
      'Toca «Compartir estado» y elige la app.',
    ],
  ),
  TourStop(
    icon: Icons.widgets_outlined,
    color: AppPalette.success,
    title: 'Widget de inicio',
    web: false,
    body: 'Acaplayer en la pantalla de inicio del teléfono, con la portada, los controles y una mascota que canta contigo.',
    steps: [
      'En la pestaña General: Ajustes › Inicio y widget.',
      'Toca «Agregar a la pantalla de inicio» y confirma dónde ponerlo.',
      'En «Mascota» elige quién acompaña los cantos, o ninguna.',
      'Los botones anterior, reproducir y siguiente son ahora más grandes, y el chip con llama muestra tu racha.',
    ],
    action: TourAction.homeSettings,
  ),
  TourStop(
    icon: Icons.directions_car_outlined,
    color: _blue,
    title: 'Android Auto',
    web: false,
    body: 'Acaplayer aparece entre las apps de música del coche: tus listas, favoritas y el catálogo '
        'en la pantalla del auto, con búsqueda por voz.',
    steps: [
      'Conecta el teléfono al coche como siempre (cable o inalámbrico).',
      'En la pantalla del auto abre Acaplayer desde el selector de apps de música.',
      'Pestañas: Favoritas, Mis listas, Recientes y Explorar (álbumes, artistas, listas inteligentes…).',
      'Di «pon [nombre de la canción] en Acaplayer» para buscar por voz.',
      'En el reproductor del coche hay botones de «Favorita» y «Aleatorio».',
    ],
  ),
  TourStop(
    icon: Icons.touch_app_outlined,
    color: _violet,
    title: 'Reproductor y gestos',
    body: 'La portada ocupa toda la pantalla y casi todo se maneja con el dedo. El siguiente canto se prepara '
        'mientras suena el actual, así la portada y la letra ya están listas al cambiar.',
    steps: [
      'Desliza la portada a los lados para cambiar de canción; tócala dos veces para marcarla favorita.',
      'Los botones ⟲10 y ⟳10 retroceden o adelantan 10 segundos.',
      'Arrastra el reproductor hacia abajo para cerrarlo.',
      'En el mini reproductor: desliza arriba para abrirlo, a los lados para cambiar y abajo para detener.',
      'Mantén pulsada una canción en una lista para ver su menú.',
    ],
  ),
  TourStop(
    icon: Icons.speed,
    color: _coral,
    title: 'Para ensayar a solas',
    web: false,
    body: 'Baja la velocidad sin cambiar el tono, une las canciones con un fundido suave y ajusta el sonido a tu gusto.',
    steps: [
      'En el reproductor toca ⋮ › «Velocidad» para ir de 0,5× a 2×; ahí mismo puedes subir o bajar el tono.',
      'En ⋮ › «Repetir tramo A–B» marcas el pasaje que quieres repetir.',
      'En ⋮ › «Ecualizador» actívalo y elige Plano, Voces, Graves, Agudos o Coro.',
      'En la pestaña General: Ajustes › Reproducción › «Fundido entre canciones».',
    ],
    action: TourAction.equalizer,
  ),
  TourStop(
    icon: Icons.inbox_outlined,
    color: _copper,
    title: 'Empezar es más fácil',
    body: 'Cuando Favoritas, Descargas, Listas o Archivos locales están vacías, la pantalla explica qué hacer '
        'y te propone por dónde empezar.',
    steps: [
      'En Biblioteca entra a una pestaña vacía: verás un botón para explorar el catálogo, crear una lista o importar archivos.',
      'En Favoritas vacía, «Empieza por estas» sugiere cantos de lo último que escuchaste o del catálogo, con su corazón a la vista.',
      'Toca el corazón de una sugerencia y ya tienes tu primera favorita.',
    ],
    webBody: 'Cuando Favoritas o Listas están vacías, la pantalla explica qué hacer y te propone por dónde empezar.',
    webSteps: [
      'En Biblioteca entra a una pestaña vacía: verás un botón para explorar el catálogo o crear una lista.',
      'En Favoritas vacía, «Empieza por estas» sugiere cantos de lo último que escuchaste o del catálogo, con su corazón a la vista.',
      'Toca el corazón de una sugerencia y ya tienes tu primera favorita.',
    ],
  ),
  TourStop(
    icon: Icons.auto_awesome_outlined,
    color: _indigo,
    title: 'Tu biblioteca, más lista',
    body: 'Listas que se arman solas, filtros que se recuerdan, una búsqueda que perdona errores y tus estadísticas.',
    steps: [
      'En la pestaña Listas, mira «Listas inteligentes»: más escuchadas, nunca escuchadas y otras.',
      'En una lista de canciones, ordena con «Predeterminado» o filtra por «Descargadas» y «Favoritas».',
      'En el buscador escribe sin acentos o con un error; «Buscar en letras» busca también en las letras guardadas.',
      'En Biblioteca, el icono de arriba a la derecha abre tus estadísticas.',
    ],
    webSteps: [
      'En la pestaña Listas, mira «Listas inteligentes»: más escuchadas, nunca escuchadas y otras.',
      'En una lista de canciones, ordena con «Predeterminado» o filtra por «Favoritas».',
      'En el buscador escribe sin acentos o con un error; «Buscar en letras» busca también en las letras guardadas.',
      'En Biblioteca, el icono de arriba a la derecha abre tus estadísticas.',
    ],
    action: TourAction.stats,
  ),
  TourStop(
    icon: Icons.cloud_download_outlined,
    color: _teal,
    title: 'Sin conexión, respaldo y enlaces',
    web: false,
    body: 'Lleva tus cantos y sus letras sin internet, pasa tus datos a otro teléfono y comparte con un enlace.',
    steps: [
      'En una lista, el botón de descarga de arriba baja todas sus canciones con sus letras.',
      'En la pestaña General: Ajustes › Historial y respaldo › «Exportar respaldo» guarda tus datos en un archivo.',
      'En el otro teléfono, «Importar respaldo» en el mismo lugar.',
      'En el menú de una canción toca «Compartir»; en una de tus listas, ⋮ › «Compartir lista».',
    ],
  ),
  TourStop(
    icon: Icons.tune,
    color: _blue,
    title: 'Ajustes a tu medida',
    body: 'Los ajustes ahora están ordenados por temas, y debajo de cada uno se lee cómo está.',
    steps: [
      'En la pestaña General, toca un tema de Ajustes para ver sus opciones.',
      'En Ajustes › Apariencia › Rendimiento: Automático detecta teléfonos con poca memoria y los aligera solo; también puedes forzar Ligero o Completo.',
      'Ahí mismo eliges el modo oscuro, el «Color de acento» y la «Tipografía».',
    ],
    action: TourAction.appearanceSettings,
  ),
  TourStop(
    icon: Icons.coffee_outlined,
    color: _copper,
    title: 'Invítame un café',
    web: false,
    body: 'Si Acaplayer te sirve, puedes colaborar con un pago único por Google Play. No es suscripción y no desbloquea nada: ayuda a pagar los servidores.',
    steps: [
      'En la pestaña General, toca la tarjeta «Invítame un café».',
      'Elige 1, 3 o 5 cafés y confirma con Google Play.',
    ],
    action: TourAction.coffee,
  ),
];
