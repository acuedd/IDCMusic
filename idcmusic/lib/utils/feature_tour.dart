/// Contenido de la «Guía de novedades»: un recorrido por las funciones de la
/// versión con los pasos exactos para llegar a cada una. Se muestra una vez
/// tras actualizar y queda disponible en Ajustes › Acerca de.
library;

import 'package:flutter/material.dart';

/// Versión que describe la guía. Al cambiarla, la guía vuelve a mostrarse
/// una vez a quien actualice.
const kFeatureTourVersion = '4.0.0';

/// Clave de preferencias: última versión cuya guía se dio por vista.
const kFeatureTourSeen = 'featureTourSeen';

/// Acción directa opcional al final de una parada («Abrir ahora»).
enum TourAction { none, stats, equalizer, savedMessages }

class TourStop {
  final IconData icon;
  final String title;
  final String body;

  /// Pasos para llegar, en orden; se numeran en pantalla.
  final List<String> steps;
  final TourAction action;

  const TourStop({
    required this.icon,
    required this.title,
    required this.body,
    required this.steps,
    this.action = TourAction.none,
  });
}

const List<TourStop> kFeatureTour = [
  TourStop(
    icon: Icons.directions_car_outlined,
    title: 'Android Auto',
    body: 'Acaplayer ya aparece entre las apps de música del coche: tus listas, favoritas y el catálogo '
        'en la pantalla del auto, con búsqueda por voz.',
    steps: [
      'Conecta el teléfono al coche como siempre (cable o inalámbrico).',
      'En la pantalla del auto abre Acaplayer desde el selector de apps de música.',
      'Pestañas: Favoritas, Mis listas, Recientes y Explorar (álbumes, artistas, listas inteligentes…).',
      'Di «pon [nombre de la canción] en Acaplayer» para buscar por voz.',
    ],
  ),
  TourStop(
    icon: Icons.wb_sunny_outlined,
    title: 'Mensaje de hoy',
    body: 'Cada día un versículo o una frase de ánimo en Inicio, con una canción que va con el mensaje. '
        'Funciona sin conexión.',
    steps: [
      'En Inicio, la tarjeta «Mensaje de hoy» está debajo del buscador.',
      'Toca el marcador para guardarlo; «Guardados» abre tu colección.',
      'Toca ▶ para oír la canción sugerida o el icono de compartir para enviar mensaje y canción.',
      'Mantén pulsado el texto para copiarlo.',
      'En General › Inicio y widget eliges la hora de la notificación diaria o la apagas.',
    ],
    action: TourAction.savedMessages,
  ),
  TourStop(
    icon: Icons.edit_note,
    title: 'Mis notas por canción',
    body: 'Tu cuaderno de coro: estrellas, tono, la voz que cantas y un apunte libre. '
        'Las estrellas se ven en las listas y todo entra en el respaldo.',
    steps: [
      'Abre una canción en el reproductor y toca el icono de notas, el último de la fila junto a compartir.',
      'O arrastra la portada hacia arriba: debajo de los controles están las tarjetas de letra y «Mis notas».',
      'O mantén pulsada una canción en cualquier lista y elige «Mis notas».',
      'Elige las estrellas, escribe el tono y marca Soprano, Contralto, Tenor o Bajo.',
      'Se guarda al cerrar la hoja.',
    ],
  ),
  TourStop(
    icon: Icons.replay_10,
    title: 'Para ensayar',
    body: 'Repite un pasaje, cambia la velocidad sin alterar el tono y encadena las canciones con un fundido suave.',
    steps: [
      'En el reproductor, los botones ⟲10 y ⟳10 están debajo de reproducir.',
      'Toca ⋮ arriba a la derecha › «Velocidad» para ir de 0.5× a 2× en pasos de 0.05.',
      'General › Reproducción › «Fundido entre canciones» para elegir 2, 4 o 6 segundos.',
    ],
  ),
  TourStop(
    icon: Icons.equalizer,
    title: 'Ecualizador',
    body: 'Ajustes Plano, Voces, Graves, Agudos y Coro, o cada banda a mano. Se recuerda al volver a abrir la app.',
    steps: [
      'En el reproductor toca ⋮ › «Ecualizador».',
      'O en General › Reproducción › «Ecualizador».',
      'Actívalo con el interruptor y elige un ajuste.',
    ],
    action: TourAction.equalizer,
  ),
  TourStop(
    icon: Icons.insights,
    title: 'Estadísticas de escucha',
    body: 'Minutos por semana, racha de días seguidos y tus canciones y artistas más escuchados. Todo se calcula en el teléfono.',
    steps: [
      'En Biblioteca toca el icono de estadísticas, arriba a la derecha.',
      'O en General › Historial y respaldo › «Estadísticas de escucha».',
      'Cambia entre 7 días, 30 días o siempre.',
    ],
    action: TourAction.stats,
  ),
  TourStop(
    icon: Icons.auto_awesome_outlined,
    title: 'Listas inteligentes',
    body: 'Listas que se arman solas: Más escuchadas, Nunca escuchadas, Añadidas recientemente, '
        'Descargadas sin escuchar y Favoritas de cada artista.',
    steps: [
      'Abre la pestaña Listas.',
      'Están en la sección «Listas inteligentes», encima de tus listas.',
      'Se reproducen como cualquier lista y se actualizan solas.',
    ],
  ),
  TourStop(
    icon: Icons.filter_list,
    title: 'Orden y filtros',
    body: 'En cualquier lista de canciones puedes ordenar y ver solo las descargadas o las favoritas. '
        'Cada pantalla recuerda tu elección.',
    steps: [
      'Abre un tema, un artista, Favoritas, Descargas o una de tus listas.',
      'Toca «Predeterminado» para ordenar por título, artista o lo más reciente.',
      'Toca «Descargadas» o «Favoritas» para filtrar.',
    ],
  ),
  TourStop(
    icon: Icons.search,
    title: 'Búsqueda que perdona',
    body: 'Escribe sin acentos o con un error y la encuentra igual. También busca dentro de las letras guardadas.',
    steps: [
      'Toca el buscador de Inicio.',
      'Al abrirlo verás tus últimas búsquedas; puedes borrarlas una a una.',
      'Activa «Buscar en letras» para buscar también en las letras descargadas.',
    ],
  ),
  TourStop(
    icon: Icons.cloud_download_outlined,
    title: 'Sin conexión y respaldo',
    body: 'Las letras se guardan junto con la descarga, puedes descargar listas completas y llevarte tus datos a otro teléfono.',
    steps: [
      'En una lista, el botón de descarga de arriba baja todas sus canciones con sus letras.',
      'General › Historial y respaldo › «Exportar respaldo» guarda favoritas, listas, notas y mensajes en un archivo.',
      'En el otro teléfono, «Importar respaldo» y elige combinar o reemplazar.',
    ],
  ),
  TourStop(
    icon: Icons.share_outlined,
    title: 'Compartir con enlace',
    body: 'Comparte una canción o una lista completa. Quien tiene la app la abre directo; quien no, llega a la tienda.',
    steps: [
      'En el reproductor o en el menú de una canción toca «Compartir».',
      'En una de tus listas, el menú ⋮ › «Compartir lista» envía hasta 200 canciones en un enlace.',
    ],
  ),
  TourStop(
    icon: Icons.touch_app_outlined,
    title: 'Gestos',
    body: 'Atajos con el dedo para moverte más rápido.',
    steps: [
      'Arrastra el reproductor hacia abajo para cerrarlo.',
      'Desliza la portada a los lados para cambiar de canción; tócala dos veces para marcarla favorita.',
      'En el mini reproductor: desliza arriba para abrirlo, a los lados para cambiar y abajo para detener.',
      'Mantén pulsada una canción para ver su menú.',
    ],
  ),
  TourStop(
    icon: Icons.coffee_outlined,
    title: 'Invítame un café',
    body: 'Si Acaplayer te sirve, puedes colaborar con un pago único por Google Play. No es suscripción y no desbloquea nada: ayuda a pagar los servidores.',
    steps: [
      'General › «Apoya Acaplayer».',
      'Elige 1, 3 o 5 cafés y confirma con Google Play.',
    ],
  ),
];
