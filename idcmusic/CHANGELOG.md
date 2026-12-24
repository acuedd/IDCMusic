# Acaplayer
Música cristiana a capela, sin cuenta y sin anuncios.

## [Sin publicar]

### Rendimiento
* Inicio ya no se recompone entero al pausar, reanudar o cambiar de canción: solo observa si hay cola, y las novedades, artistas y temas dejan de recalcularse a cada toque.
* El progreso del mini reproductor sale de un único flujo de datos compartido, así que al redibujarse ya no vuelve a suscribirse ni parpadea.
* El catálogo se organiza una sola vez al cargar (canciones por álbum, novedades, artistas, temas, «descubre hoy») y la lectura de la caché y de la respuesta del servidor se hace fuera del hilo de la interfaz: el arranque no congela el splash.
* Favoritas y descargas responden al instante aunque haya cientos: marcar una favorita o ver avanzar una descarga solo redibuja esa fila, y la barra de pestañas deja de redibujarse con cada tramo de descarga.
* Biblioteca › Artistas, Álbumes y Descargadas, y los resultados de búsqueda, construyen solo lo que se ve en pantalla y se deslizan con fluidez con cientos de elementos.
* Las portadas en listas, miniaturas y en la lista de reproducción se decodifican al tamaño que se muestra, con mucha menos memoria y el mismo aspecto.
* «Aleatorio» sobre todo el catálogo o sobre una lista grande arranca con una muestra de hasta 300 canciones en vez de cargar las 2000.
* La cola se guarda agrupando cambios seguidos (y de inmediato al detener o cerrar), y la notificación y Android Auto no reconstruyen la lista si no cambió.
* El total en MB de Descargadas y de Ajustes sale de un valor en memoria en vez de medir cada archivo al abrir la pantalla.

### Reproductor
* Si una canción descargada ya no está en el teléfono, el aviso lo dice así («el archivo descargado ya no está en el teléfono») en lugar de culpar al servidor, y la lista de descargas se refresca sola.

### Interno
* Los registros de tráfico con el servidor solo se emiten en compilaciones de desarrollo.

## [4.0.2] - 24 de diciembre de 2026

### Reproductor
* El fundido entre canciones ya no suena como un apagón: baja con una curva más natural hasta un cuarto del volumen (antes casi silencio) y la siguiente canción recupera el volumen en un tercio del tiempo elegido. Con 6 s, el tramo bajo pasa de 12 s a 8 s y nunca deja de oírse.

### Inicio
* Al compartir el mensaje del día, el texto va acompañado de la portada del disco de la canción sugerida. Si la portada no está disponible, se comparte solo el texto, como antes.

### Ajustes
* El color de acento va plegado: se ve el nombre y una muestra del color actual, y la paleta aparece al tocarlo.
* La tipografía elegida (Auto, Lato o la nueva Nunito) ahora se aplica a toda la app; antes varios textos tenían Lato fijo.
* Nunito, con licencia abierta y cobertura completa del español, sustituye a dos fuentes que venían empaquetadas sin usarse y sin acentos ni ñ.

### Accesibilidad
* Con la fuente del sistema agrandada la app ya no se desborda: los accesos rápidos de Inicio van en dos columnas, «Reproducir» y «Aleatorio» quedan como botones de icono (con su rótulo para el lector de pantalla), el selector de tipografía baja debajo de su título, las pestañas de Biblioteca omiten el contador y la cabecera de la cola va en columna.
* El tamaño de texto del sistema se respeta hasta 1,5×.

## [4.0.1] - 24 de diciembre de 2026
Arreglo del modo aleatorio del reproductor.

### Reproductor
* El aleatorio ahora lo lleva el motor de audio: «anterior» vuelve a la canción que sonó antes, al terminar una canción la siguiente también es al azar, y la notificación, la Now Bar de Samsung y Android Auto muestran el mismo estado que el botón.
* La cola de reproducción muestra el orden en que van a sonar las canciones cuando el aleatorio está activo, con la actual resaltada y el contador sobre ese orden. Mientras está activo no se puede arrastrar para reordenar.
* «Reproducir a continuación» respeta su nombre también en aleatorio: la canción entra justo después de la que suena.

## [4.0.0] - 23 de diciembre de 2026
La app se llama Acaplayer, estrena imagen y reúne todo lo construido desde la 3.6.0: reproductor nuevo, biblioteca con listas inteligentes, práctica coral, Android Auto y uso sin conexión. Sin cuenta, sin anuncios y sin servicios de Google.

### Práctica coral
* Las pistas Vox Estudio (una voz por grabación: Soprano, Contralto, Tenor, Barítono, Bajo, Melodía…) se reconocen y se agrupan por canto aunque sus títulos tengan erratas o acentos distintos. En Listas › «Práctica coral» aparece un canto por fila con sus voces; «Ver pistas sueltas» muestra la lista de siempre. Se puede desactivar en Ajustes › Reproducción › «Agrupar pistas Vox Estudio por canto».
* Modo práctica (desde esa lista, el menú de la canción o el botón «Practicar» del reproductor): cambia de voz sin perder el punto, repite un tramo A–B de 1 a 10 veces con pausa opcional de 2 s, guarda tramos como secciones (Intro, Estrofa 1, Coro…), ajusta la velocidad de 0.5× a 1.5× y el tono en semitonos (solo Android), cuenta 1-2-3-4 antes de entrar y muestra la letra y tus notas. Recuerda tu voz en cada canto y abre la misma voz en los demás.
* Las pistas Vox Estudio son una clasificación aparte: no salen en Biblioteca, Aleatorio, Nuevas, búsqueda, artistas, álbumes ni radio, para no romper el flujo de escucha. Un enlace compartido a una de estas pistas abre el modo práctica.

### Android Auto
* Acaplayer aparece entre las apps de música del coche: Favoritas, Mis listas, Recientes y Explorar (nuevas, álbumes, artistas, listas inteligentes, descargadas, mis canciones y todo el catálogo), búsqueda por voz («pon Sublime gracia en Acaplayer») y control de la reproducción. Lo que se elige en el coche arma la misma cola que en el teléfono.
* La notificación y los controles de la pantalla de bloqueo pasan a la sesión multimedia propia de la app: «anterior» reinicia la pista pasados 3 s y los saltos de ±10 s de los auriculares coinciden con los del reproductor.

### Reproductor
* Portada a pantalla completa con título, favorita, progreso y controles encima; debajo asoma la tarjeta de letra o de notas. Arrastrar hacia arriba baja a las tarjetas, hacia abajo cierra; deslizar a los lados cambia de canción y el doble toque marca favorita.
* Letra rediseñada: vista previa en tarjeta y letra completa en una hoja grande con secciones resaltadas, tamaño ajustable y botón para copiar. Letras sin conexión: se guardan con la descarga y las que ya viste quedan disponibles sin red.
* «Mis notas» por canción: estrellas, tono, la voz que cantas y un apunte libre, a la vista en el reproductor y en las listas; entran en el respaldo.
* Para ensayar: botones de −10 y +10 segundos, velocidad fina de 0.5× a 2× en pasos de 0.05, fundido entre canciones (2, 4 o 6 s) y ecualizador en Android con presets Plano, Voces, Graves, Agudos y Coro.
* Cola visible, temporizador para dormir, radio opcional al terminar la cola (mismo artista, álbum o tema), y al abrir la app se retoma la última sesión en el punto exacto.
* Controles de reproducción: Ajustes › Reproducción muestra si están activos y abre el ajuste exacto del sistema; se avisa una vez si la música empieza con los controles ocultos. Funcionan también en la Now Bar de Samsung.

### Biblioteca, listas y búsqueda
* Listas inteligentes en Listas: «Más escuchadas», «Nunca escuchadas», «Añadidas recientemente», «Descargadas sin escuchar», «Favoritas de» cada artista y «Práctica coral».
* Orden y filtros en todas las listas (título, artista, más recientes; solo descargadas o favoritas), con memoria por pantalla.
* Búsqueda tolerante a acentos y errores («alelulla» encuentra «Aleluya»), agrupada por canciones, artistas y álbumes, con búsqueda dentro de las letras guardadas y las últimas 10 búsquedas a mano.
* Historial de escucha en el teléfono: «Escuchado recientemente», «Tus más escuchadas» y estadísticas (minutos por semana, racha, canciones distintas y top 10 por 7 días, 30 días o siempre). Nada se envía al servidor.
* Descargas: «Descargar todo» por lista, en Favoritas y en tus listas; «Solo con wifi»; al borrar descargas se borran también las letras guardadas. Importación de audios propios en Biblioteca › Locales.
* Respaldo de favoritas y listas a un archivo, e importación combinando o reemplazando.
* Compartir: una canción envía su enlace directo (acaplayer.info/s/…); una lista completa se comparte con un enlace de hasta 200 canciones que quien tiene la app importa con un toque.

### Inicio y mensajes
* «Mensaje de hoy»: un versículo (Reina-Valera 1909) o una frase de ánimo distinta cada día, con una canción sugerida; se puede copiar, compartir, guardar en «Mensajes guardados» u ocultar. Notificación diaria opcional a la hora que elijas.
* Accesos rápidos a Aleatorio, Descargadas, Nuevas y Recientes; catálogo guardado en caché para seguir navegando sin conexión; pantallas de «Sin conexión» y de carga claras, con «Reintentar» e «Ir a mi biblioteca».
* Guía de novedades al actualizar, con los pasos para llegar a cada función; se puede volver a ver en General › Acerca de.

### Imagen, gestos y accesibilidad
* Paleta naranja derivada del logo, en modo oscuro y claro; icono adaptativo nuevo (audífonos con clave de sol, cruz y paloma) con versión monocroma; pantalla de inicio con el emblema y el lema «A capela, para la gloria de Dios».
* Gestos en el mini reproductor (arriba abre, lados cambian, abajo detiene), mantener pulsado para avanzar o retroceder rápido y menú contextual de canción con pulsación larga. Vibración sutil y ayudas en los botones.
* Etiquetas para TalkBack en botones, portadas, progreso y colores; «atrás» en una pestaña vuelve a Inicio antes de salir.

### Apoyo y privacidad
* «Invítame un café» (1, 3 o 5 cafés, pago único por Google Play, sin suscripción ni desbloqueos) con insignia «Colaborador» y un recordatorio discreto cada 30 días de uso.
* Se eliminó el inicio de sesión con Google y se retiraron las notificaciones push y Firebase: favoritas, listas e historial viven solo en el dispositivo. El aviso de actualización se verifica con Google Play.
* «Novedades» se lee del propio paquete de la app y funciona sin conexión.

## [3.6.0] - 23 de diciembre de 2026
* La app se llama Acaplayer y estrena paleta naranja derivada del logo, en modo oscuro y claro.
* Reproductor renovado: controles grandes, cola visible, velocidad de reproducción, temporizador para dormir y transición animada desde el mini reproductor.
* Al abrir la app se retoma la última sesión en el punto exacto donde quedó.
* Inicio con accesos rápidos a Aleatorio, Descargadas y Recientes, y catálogo guardado en caché para seguir navegando sin conexión.
* Descargas: botón "Descargar todo" por lista y opción "Solo con wifi" en Ajustes.
* Importación de archivos de audio del teléfono en la pestaña Locales de la Biblioteca.
* Favoritas, Mis listas y Ajustes rediseñados; cada ajuste con su propio icono de color.
* Nueva pantalla de Información con el disclaimer y los agradecimientos a la vista, y Novedades en formato de tarjeta.
* Pantallas de carga con esqueletos y mensajes claros cuando no hay conexión.
* Limpieza interna: se retiraron pantallas y componentes que ya no se usaban.
* Se eliminó por completo el inicio de sesión con Google: la app no pide ni guarda cuenta; favoritas y listas viven solo en el dispositivo.
* Se retiran las notificaciones push y Firebase: la app ya no usa ningún servicio de Google.

## [3.5.8] - 14 de mayo de 2022
* Migración a Flutter 2.10.3 y SDK de Android más reciente, con soporte para versiones nuevas del sistema.
* Nuevo punto de conexión de la API.
* Información de patrocinadores actualizada.

## [3.5.7] - 10 de diciembre de 2021
* Letras de las canciones con una interfaz mejorada.
* Información del autor de la app.

## [3.5.6] - 8 de diciembre de 2021
* Letras (anotaciones) por canción.
* Lista de reproducción dentro del reproductor, con mejor interfaz.
* Inicio de sesión con Google en dispositivos Apple.
* Corrección de la portada en la página del reproductor.
* Sincronización opcional de canciones favoritas.
* Actualización de paquetes para mayor compatibilidad.

## [3.5.4] - 17 de noviembre de 2021
* Notificaciones dentro de la app.
* Nuevo estilo del botón de reproducir en álbumes y artistas, y nueva página de artista.
* Correcciones de interfaz en pantallas con zoom activado.
* Texto del disclaimer actualizado.

## [3.5.0] - 11 de noviembre de 2021
* Mezclas diarias para descubrir música.
* Página con todos los artistas y navegación por artista.
* Nueva forma de navegar las canciones y fila extra de álbumes en Inicio.
* Portada animada en el reproductor y mejor gesto en el mini reproductor.
* Corrección de descargas desde otros servidores.

## [3.4.1] - 8 de noviembre de 2021
* Mejoras en la interfaz.
* Opción para compartir el nombre de una canción.
* Mejor caché de imágenes con conexión limitada.
* Autenticación de usuarios.
* Mejoras generales de rendimiento.

## [3.2.0] - 17 de mayo de 2021
* El mini reproductor actualiza sus datos al cambiar de canción en una lista.
* Corrección al elegir una lista para reproducir la canción correcta.
* Imagen estática en el mini reproductor en lugar del disco animado, para dispositivos con poca memoria.
* Primera versión del mini reproductor, sobre la barra de navegación.

## [3.1.2] - 30 de abril de 2021
* Corrección de la información de la tienda.
* Corrección de la versión en iOS.

## [3.0.1] - 3 de abril de 2021
* Cambio y carga de listas de reproducción con interacción del usuario.
* Nueva librería de audio.
* Barra de búsqueda.
* Temas personalizables.
* Página de información con contacto.

## [3.0.0] - 3 de diciembre de 2020
* Reescritura de la app con Provider en lugar de BLoC.
* Modelo de inicio conectado a la API.
* Animaciones y carrusel de álbumes en Inicio.

## [2.7.0] - 25 de septiembre de 2020
* Sitio web para cargar la biblioteca musical.
* API con canciones, autores, metadatos y filtros.

## [2.5.0] - 25 de mayo de 2020
* Mejor comportamiento al cargar otra lista.
* Menor consumo de memoria en dispositivos de gama media.
* Backend para guardar canciones, álbumes y autores.

## [2.4.0] - 3 de abril de 2020
* Patrón BLoC en todo el proyecto.
* Interfaz para navegar entre álbumes y canciones.

## [2.0.8] - 1 de marzo de 2020
* Storyboard de Acapella Music.

## [2.0.5] - 11 de octubre de 2019
* Diálogo de presentación, patrocinador en Información y contacto por WhatsApp.

## [1.0.0] - 23 de septiembre de 2019
* Agenda, oradores y eventos.

## [0.1.0] - 24 de agosto de 2019
* Primera versión alfa.
