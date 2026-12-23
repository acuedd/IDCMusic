# 12. Inventario de `develop` y plan para portar las mejoras de v0.1

Fecha: 2026-12-23. Base: `origin/develop` en `a725c14` (2022-05-28), versión 3.5.8+46,
77 archivos Dart, unas 9.300 líneas, Dart `>=2.7.0 <3.0.0` (sin null safety), Flutter 2.10,
AGP 4.2, Gradle 7.4, compileSdk 31. Ver el aviso en [README.md](README.md).

## 1. Qué tiene la app real (y la base de 2021 no)

| Área | Qué hay en develop | Dónde |
|------|--------------------|-------|
| Pestañas | Android: En línea, **Descargas**, Favoritas, General. iOS: sin Descargas. `PageView` + `BubbleBottomBar`. | `lib/ui/page/tab/tab_navigator.dart` |
| Inicio | Álbumes, artistas, "Para ti", recientes y **tres daily mixes**; diálogo de actualización según `versionApp`; registro de bienvenida. | `tab/home_page.dart`, `model/home_model.dart` |
| Catálogo | Todos los álbumes, todas las canciones, **todos los artistas**, página de álbum, **página de artista**, **búsqueda con historial**. | `album_full_page`, `songs_all_page`, `artist_full_page`, `album_page`, `artist_page`, `search_page` |
| Descargas | Botón en cada canción, en el reproductor y en el carrusel, con permiso de almacenamiento; archivo en documentos de la app `<songid>`; lista persistida en `localstorage`; el reproductor usa `Audio.file` si está descargada. Solo Android. | `model/download_model.dart`, `ui/widgets/songItem.dart:124`, `model/song_model.dart:128-194`, `tab/download_page.dart` |
| Reproductor | `assets_audio_player` con playlist, notificación y controles de pantalla de bloqueo, loop, shuffle propio (`Utils.shuffle`), mini reproductor, carrusel de portada, página completa, **anotaciones** por canción (`getAnnotations`). | `model/song_model.dart`, `ui/widgets/player_widget.dart`, `player_carousel.dart`, `ui/page/player_page.dart` |
| Cuenta | Login con Google vía Firebase Auth; `registerUser` y `login` en el backend; `tokenGenius`; biblioteca de usuario; sincronización de favoritos (`checkUpDateFavoriteList`; `saveFavoriteList` es un stub que no llama al servidor). | `service/authenticate.dart`, `ui/page/user_library.dart` |
| Push | Firebase Messaging, topics `new_releases` y por plataforma, pantalla de notificación. Falta `android/app/google-services.json` en el repo (sí está el plist de iOS). | `service/push_notificacions_service.dart`, `notification_screen.dart` |
| Otros | Compartir (`flutter_share`), bienvenida con disclaimer, "Acerca de" con patrocinadores, changelog desde GitHub raw, tema (oscuro, color, fuente), orientación vertical. | `utils/functions.dart`, `welcome_page.dart`, `about.dart`, `theme_model.dart` |

API: POST `{base}/webservice.php` con `o=<uuid>`; operaciones `songs`, `collections`,
`authors`, `registerUser`, `versionApp`, `login`, `login_uid`, `checkUpDateFavoriteList`,
`saveFavoriteList`, `getAnnotations` (`lib/utils/url.dart:76-86`,
`lib/service/base_repository.dart`). Base `https://acaplayer.info`. El mock
`tools/mock-backend/server.py` cubre hoy `songs` y `collections`; hay que añadir el resto.

## 2. Qué se rescata de `feature/v0.1-stabilization`

| Pieza | Estado | Cómo entra en develop |
|-------|--------|-----------------------|
| Motor de audio `lib/player/audio/` (puerto `AudioEngine` + `JustAudioEngine`, `errorStream`) | Probado en emulador y con tests | Sustituye a `assets_audio_player`. Debe aceptar `AudioSource.file` para canciones descargadas. |
| `AudioPlayerBloc` (auto-skip con aviso, guardia de generación, anterior/siguiente bloqueados) | 49 tests en verde | Reemplaza la parte de reproducción de `SongModel`; `SongModel` queda como fachada o se retira. |
| Listas locales (`PlaylistsCubit`, pestaña Listas, página de lista, diálogos, selector) | Verificado en emulador | Nueva pestaña. En Android serían 5 pestañas: evaluar `NavigationBar` con 5 o mover Descargas dentro de Biblioteca. |
| `FavoritesCubit`, `ThemeCubit` | Tests | Favoritos: develop ya tiene `FavoriteModel` con sincronización parcial; se decide al portar (mantener develop y dejar el cubit fuera, o migrar datos). Tema: portar. |
| Cliente API tipado `idc_api.dart`, `RequestState`, blocs de catálogo | Tests | Ampliar con las operaciones que develop usa (authors, versionApp, login, annotations). |
| Mock backend y audios de prueba | Funciona | Ampliar operaciones. |
| Tests (`test/`) | 49 en verde | Se portan con sus módulos. |
| `Features.downloads` | Creado hoy | **Se descarta**: las descargas existen y deben seguir funcionando sin bandera. |
| Docs 00-11 y propuesta de rediseño | Base equivocada | Referencia; la propuesta de Inicio/Biblioteca/Artistas se rehace contra el Inicio real (que ya tiene artistas, búsqueda y daily mixes). |

Arreglos de UI hechos en la rama vieja (reproductor, mini reproductor, SongTile) se rehacen
sobre los widgets de develop, no se copian.

## 3. Dependencias de develop y su reemplazo en Flutter 3.50

| develop | Plan |
|---------|------|
| `assets_audio_player` | `just_audio` + `just_audio_background` (ya hecho). |
| `provider ^4` | `provider ^6` para lo existente; `flutter_bloc ^9` para los módulos portados. Convivir primero, unificar después. |
| `dio ^4`, `http ^0.13` | `dio ^5`, `http ^1`. |
| `firebase_core/auth/messaging`, `google_sign_in ^5` | Versiones actuales; `google_sign_in 7` cambia la API de inicio de sesión. Necesita `google-services.json`. |
| `permission_handler ^6` | Actual. En Android 10+ las descargas a documentos de la app no requieren permiso de almacenamiento: simplificar. |
| `localstorage ^4` | Actual, o migrar favoritos y descargas a `shared_preferences` JSON como ya hace `PlaylistsCubit`, leyendo el formato viejo una vez. |
| `package_info`, `device_info_plus` | `package_info_plus`, `device_info_plus`. |
| `flutter_share`, `launch_review`, `flutter_web_browser`, `flutter_mailer` | `share_plus`, `in_app_review`, `url_launcher` (web y mailto). |
| `bubble_bottom_bar`, `row_collection`, `pull_to_refresh`, `toast`, `after_layout` | `NavigationBar` M3, quitar, `RefreshIndicator`, `SnackBar`, `addPostFrameCallback`. |
| `cached_network_image`, `shimmer`, `marquee`, `flutter_markdown`, `markdown_widget` | Actualizar; dejar un solo paquete de markdown. |
| `typicons_flutter`, `flutter_vector_icons`, `cupertino_icons` | Revisar uso real; preferir `Icons` de Material. |

## 4. Plan de portado, por fases y con criterio de salida

**Fase 0. Toolchain, sin cambiar funciones.** Flutter 3.50 con fvm, null safety en los 77
archivos, AGP 8 / Gradle 8 / Kotlin actual, compileSdk 35, reemplazo de dependencias de la
tabla 3 (excepto el audio, que va en la fase 1 porque `assets_audio_player` no compila con
AGP 8; se deja un motor provisional mínimo o se adelanta la fase 1). Salida: la app compila,
arranca en el emulador contra el mock y todas las pantallas del inventario abren.

**Fase 1. Motor de audio y descargas.** Portar `AudioEngine`, `JustAudioEngine` y
`AudioPlayerBloc`; `_source` usa `AudioSource.file` cuando `DownloadModel.isDownload`;
auto-skip, anterior/siguiente bloqueados, notificación y pantalla de bloqueo. Salida: en el
emulador, una canción descargada se reproduce en modo avión; una URL rota se salta con
aviso; tests del bloc en verde.

**Fase 2. Listas locales y tema.** Portar `PlaylistsCubit` con sus pantallas y `ThemeCubit`.
Decidir la barra de 5 destinos en Android. Salida: lo mismo que se verificó en la rama vieja.

**Fase 3. Pruebas y mock.** Portar tests, ampliar el mock con `authors`, `versionApp`,
`login`, `login_uid`, `getAnnotations`, `checkUpDateFavoriteList`. Salida: `fvm flutter test`
en verde y arranque completo contra el mock, incluido el diálogo de versión.

**Fase 4. Propuesta de rediseño, rehecha.** Contra el Inicio real: qué se mejora de
artistas, búsqueda y daily mixes existentes, y dónde encajan Biblioteca y Descargadas.

Pendientes que dependen del usuario: `google-services.json` para compilar Android con
Firebase; confirmar si Firebase/Google login siguen vigentes o se retiran; acceso al backend
real sin el anti-bot para la prueba final.

## 5. Fase 0 realizada (2026-12-23)

Hecho en `feature/v0.1-from-develop`, verificado en el emulador Android contra el mock
(`--dart-define=API_BASE=http://10.0.2.2:8787`):

- Toolchain: Flutter 3.50.4 (fvm), Dart 3.14, null safety en los 77 archivos, AGP 9 / Gradle 9,
  compileSdk de Flutter, iOS 13 mínimo. Firebase se aplica en Gradle solo si existe
  `android/app/google-services.json`; sin él la app compila y arranca, y push y login quedan
  desactivados con un aviso en el log.
- Dependencias según la tabla 3. `localstorage` se retiró: favoritas y descargas pasan a
  `SharedPreferences` como JSON y la primera vez se migra el archivo que escribía `localstorage`
  en documentos de la app (`StorageManager.readList`).
- Motor de audio: `SongModel` sobre `just_audio` + `just_audio_background` (notificación y
  pantalla de bloqueo), con `AudioSource.file` cuando la canción está descargada. Las pistas
  que no cargan se saltan y se muestra el motivo bajo la barra de progreso. Esto adelanta la
  parte mínima de la fase 1; el `AudioPlayerBloc` con guardia de generación y los botones
  anterior/siguiente bloqueados siguen pendientes.
- Descargas: sin permiso de almacenamiento (los archivos van a documentos de la app, mismo
  nombre `<songid>` que antes), con indicador de progreso en el botón y reconciliación con el
  disco al arrancar.
- Cambios de comportamiento forzados por la migración: barra inferior Material en lugar de
  `bubble_bottom_bar` (sin animación de burbuja); compartir con `share_plus`; reseña con
  `in_app_review`; enlaces con `url_launcher`; `device_id` enviado al backend pasa de
  `androidId` (ya no existe) a `Build.id`; `register_date` nulo cae a hoy; la comprobación de
  versión ya no revienta sin red; "Para ti" ya no falla con menos de 5 canciones; imágenes sin
  ruta usan el placeholder en vez de pedir la raíz del servidor.
- Mock: parsea parámetros en query string y cuerpo, y responde `authors`, `versionApp`,
  `registerUser`/`login`/`login_uid`, `checkUpDateFavoriteList` y `getAnnotations`.

Evidencia en `evidence/develop/`: Inicio con mixes y 4 pestañas, reproductor, pestaña
Descargas con una canción descargada, y reproducción en modo avión tras reinicio (0 peticiones
al mock). Google Sign-In, push, compartir, reseña y la build de iOS no se han probado en
dispositivo. `fvm flutter analyze`: 0 errores (quedan avisos de imports sin uso y deprecaciones
de `material.dart`).

## 6. Fase 1 realizada (2026-12-23)

Hecho en `feature/v0.1-from-develop`, verificado en el emulador contra el mock.

- **Puerto `AudioEngine`** (`lib/player/audio/audio_engine.dart`): `EngineSnapshot`, `RepeatMode`,
  `EngineFailure` y `LocalPathResolver`. `JustAudioEngine` lo implementa sobre just_audio +
  just_audio_background: cola con `MediaItem` (notificación y pantalla de bloqueo con título,
  autor y álbum), `AudioSource.file` cuando el resolutor devuelve ruta local, errores de
  `errorStream` y del rechazo de `play()` traducidos a mensajes cortos (404, sin red, formato).
  El `RepeatMode` propio choca con el que exporta `material.dart` en Flutter 3.50: se importa
  material con `hide RepeatMode` donde se usa.
- **`SongModel`** sigue siendo `ChangeNotifier` con provider (no se trajo el bloc: la UI de
  develop consume `SongModel` en 12 archivos), pero absorbe la lógica del `AudioPlayerBloc`
  de la rama vieja: guardia de generación, `_handlingFailure` contra errores duplicados,
  `failedIds`/`currentFailed`, temporizador de carga de 12 s, salto automático tras 1,5 s de
  aviso, `canGoNext`/`canGoPrevious` (fallidas no cuentan; anterior se habilita pasados 3 s;
  con aleatorio o repetir todo basta otra pista), `next`/`previous`/`playAt` reabren la cola
  si la actual falló, `playOrPause` reintenta la fallida. `setQueue(songs, localPathOf:)` es la
  versión sin `BuildContext`; `setSongs(songs, context)` se mantiene. Las notificaciones no se
  disparan por cada avance de posición: la barra de progreso escucha `snapshots`.
- **UI**: `player_carousel.dart` deshabilita anterior/siguiente (gris claro) cuando no hay a
  dónde ir, muestra spinner mientras carga, icono de reintentar si la pista falló y una fila
  roja con el motivo y el botón "Saltar"; iconos de bucle por `RepeatMode`. `player_widget.dart`
  ya no escucha `player.playingStream`. El placeholder de imagen apuntaba a un asset que no
  existe en develop (`place_holder.jpg`); ahora usa `assets/icons/acamusic.png`.
- **Tests**: `test/model/song_model_test.dart` con un `FakeEngine` (18 casos: carga, fallo
  único, salto automático, error duplicado sin doble salto, apertura durante el aviso,
  última pista fallida, reintento, `canGoNext`/`canGoPrevious`, previous sobre fallida,
  cambio de cola olvida fallidas, sin notificaciones por posición). `fvm flutter test` en verde.

Evidencia en `evidence/develop/05..08`: aviso rojo con "Saltar" al fallar la pista 404, salto
automático a la siguiente, primera pista con Anterior en gris, última pista con Siguiente en
gris. La canción descargada siguió sonando desde el archivo local (0 GET al mock) y
`dumpsys media_session` muestra la sesión con título, autor y álbum.

## 7. Fase 2 realizada (2026-12-23)

- **Listas locales** como `PlaylistsModel` (`lib/model/playlists_model.dart`), `ChangeNotifier`
  con provider como el resto de develop; misma clave `playlists_v1` y mismo JSON que el
  `PlaylistsCubit` de la rama vieja (acepta además canciones guardadas en el formato del
  backend). Operaciones: crear, renombrar, eliminar, agregar una o varias sin duplicar,
  quitar, reordenar. 8 tests en `test/model/playlists_model_test.dart`.
- **UI**: pestaña **Listas** en la barra inferior (5 destinos en Android, 4 en iOS, donde
  Descargas no se muestra), detalle de lista con Reproducir / Aleatorio / Agregar, reordenar
  arrastrando y quitar deslizando con "Deshacer"; hoja "Agregar a lista" al mantener
  presionada cualquier canción y desde el botón nuevo del reproductor; selector de canciones
  del catálogo con búsqueda local y selección múltiple. `AppBarCarrousel` gana un `trailing`
  opcional para el menú de la lista.
- **Tema**: no se porta `ThemeCubit`; develop ya tiene `ThemeModel` (provider) con el mismo
  alcance (claro/oscuro, acento, fuente).

Evidencia en `evidence/develop/09..12`: hoja de agregar, pestaña Listas, detalle tras agregar
dos canciones desde el selector, reproducción desde la lista.

## 8. Fase 3 realizada (2026-12-23)

- `Connection` acepta un `Dio` inyectable; `test/network/connection_test.dart` cubre la
  llamada a `webservice.php` (o/f/m y filtros en query string), JSON servido como
  `text/html`, HTML del desafío anti-bot (vuelve como texto) y HTTP != 200.
- `test/model/catalog_parsing_test.dart`: conversión de `resources` a `Song` (URLs absolutas,
  sin imagen no se pide la raíz, URLs absolutas intactas, tags nulos), ida y vuelta de
  `Song.toJson`, igualdad por `songid`, `CollectionModel` y `AuthorModel`.
- `test/widgets/playlists_smoke_test.dart`: pestaña Listas vacía, diálogo de nueva lista con
  validación, detalle con Reproducir (arma la cola en `SongModel` y abre el reproductor con
  `FakeEngine`), lista inexistente. Este test destapó un bug: el reproductor abría la cola en
  `initState` y notificaba durante el build; ahora lo hace tras el primer frame.
- El mock ya respondía todas las operaciones desde la fase 0; no hizo falta ampliarlo. El
  diálogo de versión no se fuerza porque `versionApp` del mock devuelve la versión instalada.

`fvm flutter test`: 41 tests en verde.

## 9. Fase 4 realizada (2026-12-23): rediseño de Inicio, Biblioteca y artista

Aplicado el mockup "IDC Music: rediseño de Inicio, Álbumes y Artistas" sobre `develop`, con
los datos que la app ya recibe (sin cambios de backend).

- `lib/model/catalog.dart` (+ `test/model/catalog_test.dart`): a partir de colecciones,
  autores y canciones deriva novedades (con canciones, fecha desc.), álbumes vacíos al final,
  orden Recientes/A–Z/Por artista, artistas con álbumes propios y "aparece en" (match por
  nombre normalizado, "Sin autor" para canciones sin autor), temas por frecuencia de tag,
  búsqueda local, "Descubre hoy" con semilla por fecha y los tres mixes diarios.
- `HomeModel` pasa a ser provider global (`main.dart`) y carga el catálogo completo en cuatro
  peticiones (colecciones, autores, canciones hasta 2000, recientes). Se carga una vez y se
  refresca con deslizar en Inicio; las demás pantallas lo leen sin red.
- `lib/ui/widgets/cover_art.dart`: portada con degradado estable por id e iniciales cuando no
  hay `path_image` (también en `item_collection` / `item_author`).
- Inicio (`tab/home_page.dart`): saludo, búsqueda (misma `SearchPage`), accesos rápidos
  Aleatorio / Favoritas N / Mis listas N, mixes diarios, chips de temas → `SongListPage`,
  Novedades y Artistas con "Ver todo" → Biblioteca, Descubre hoy + "Ver las N canciones",
  "Lo más reciente"; se conservan el botón "?" y la comprobación de versión.
- Biblioteca (`ui/page/library/`): pestañas Álbumes (agrupado por año, vacíos atenuados),
  Artistas (filtro, letras, conteos), Canciones (filtro + Reproducir/Aleatorio) y Descargadas
  (solo Android: búsqueda, "N canciones · X MB", agrupado por álbum). Sustituye a la pestaña
  Descargas en la barra: Inicio / Biblioteca / Favoritas / Listas / General.
- Detalle de artista (`ui/page/artist_detail_page.dart`): collage de portadas, totales,
  Reproducir/Aleatorio, Álbumes, Aparece en, canciones por álbum y título con chips de tema.
- `SongListPage`: lista genérica reutilizable (tema, favoritas, "ver todas").

No se hizo: "Administrar" (borrado masivo de descargas) y la fila de descarga en curso con
porcentaje; `DownloadModel` no expone progreso por canción.

Evidencia en `evidence/develop/13-inicio-rediseno.png` … `19-tema-lista.png`.
`fvm flutter analyze --no-pub`: 0 errores. `fvm flutter test`: 49 tests en verde.

## 10. Estilo sobrio del mockup y reproductor (2026-12-23)

- `lib/utils/palette.dart`: paleta del mockup (fondo `#121A26`, superficies `#18222F` /
  `#202D3E`, acento `#005B96`, acento legible `#8FC1EA`, texto `#E7EDF5`, atenuado `#93A3B8`).
  El tema oscuro la usa y pasa a ser el predeterminado, con Lato; el claro conserva sus colores
  y el usuario puede volver a él desde General. Un color de tema elegido por el usuario se respeta.
- Tema: chips con borde y radio 8, pestañas con indicador en acento claro, botones relleno /
  tonal / contorno, slider y barra inferior con "píldora" en la pestaña activa.
- Inicio sin las tarjetas de "Mix diario" (ruido visual; los mixes siguen derivándose en el
  catálogo por si se quieren recuperar). Título "Acaplayer". Filas de canción de 48 px con
  portada generada cuando no hay imagen.
- Reproductor: los controles usaban el acento `#005B96` sobre el fondo navy y no se veían;
  ahora usan el acento claro y gris atenuado.
- Segundo plano: la notificación ya existía (just_audio_background). Se le añade el icono
  monocromo `drawable/ic_stat_acaplayer`, color de marca, descripción del canal y portada de
  respaldo con el logo de la app (`assets/icons/acamusic.png` copiado a documentos) cuando la
  canción no trae imagen. Controles: pausa, detener, siguiente / anterior y barra de progreso.
- Arreglos: "Lo más reciente" pintaba 5 filas aunque llegaran menos (RangeError al hacer
  scroll); `AlbumsPage` y `ArtistPage` pasaban el id numérico a un `String?` y reventaban.

Evidencia: `evidence/develop/20-oscuro-inicio.png` … `25-notificacion-segundo-plano.png`.
Pendiente: el botón "Play" de la pantalla de álbum conserva el degradado azul antiguo.

## 11. Mini reproductor (2026-12-23)

`lib/ui/widgets/player_widget.dart` rehecho según el mockup: barra de progreso fina arriba
(roja si la pista falló), portada de 44 px con respaldo generado, título y artista, y
controles anterior / play-pausa / siguiente con el acento claro. Anterior y siguiente se
deshabilitan cuando no hay a dónde ir; con la pista fallida el centro muestra "reintentar".
Se redibuja con `ListenableBuilder` sobre `SongModel`, igual que el reproductor completo.
Evidencia: `evidence/develop/26-mini-reproductor.png`.

## 12. Pulido visual (2026-12-24)

- Splash nativo oscuro (`flutter_native_splash`, fondo `#121A26`, logo centrado; en Android 12+
  se usa `assets/icons/splash_android12.png`, el logo con margen para que la máscara no lo
  recorte; generado con `tool/pad_splash.dart`). La ventana de Flutter también arranca oscura.
- `album_carousel` y `artist_carousel`: el botón "Play" con degradado azul se reemplaza por la
  fila Reproducir / Aleatorio de Biblioteca (`SongListPage.play`).
- `album_page`: portada con `CoverArt` (respaldo generado), título 22/w800 y artista en muted.
- `player_page`: iconos en muted; la letra va en una tarjeta "LETRA" de altura natural
  (`MarkdownBody`), quitando el encabezado "Letra" duplicado del markdown.
- Biblioteca: contadores de pestaña en muted, sin paréntesis.
- Evidencia: `evidence/develop/27-splash.png`, `28-album.png`, `29-biblioteca.png`,
  `30-reproductor-letra.png`.
## 13. Mejoras funcionales (2026-12-24)

- **Descargas**: `DownloadModel` descarga en streaming a `<songid>.part` y renombra al
  terminar (sin archivos a medias); expone `progressOf(song)` (0..1 o `null` si no hay
  `Content-Length`), `downloadMany` y `removeMany`. La fila de canción muestra un anillo de
  progreso mientras baja. La pestaña Descargadas tiene **Administrar**: selección múltiple,
  Todas/Ninguna y "Eliminar N seleccionadas" con confirmación. Tests: `test/model/download_model_test.dart`
  (servidor HTTP local; el binding de tests bloquea HTTP, se desactiva con `HttpOverrides.global = null`).
- **Cola**: `SongModel.removeFromQueue` y `moveInQueue` (ajustan el índice actual y llaman a
  `AudioEngine.removeAt/move`, nuevos en la interfaz; en just_audio `removeAudioSourceAt` /
  `moveAudioSource`). La hoja `SongListCarousel` es ahora `ReorderableListView` con arrastre,
  deslizar/X para quitar, pista actual resaltada y pistas fallidas en rojo. Tests en
  `test/model/song_model_queue_test.dart`.
- **Temporizador de apagado**: menú "⋮" del reproductor (15/30/45/60 min, cancelar); el icono
  pasa a luna con la cuenta regresiva en `SongModel.sleepRemaining` (ValueNotifier, no redibuja
  toda la pantalla). Al vencer pausa y avisa.
- **Interrupciones**: `AudioSession` configurada como música en `main` (just_audio pausa al
  desconectar auriculares y gestiona el foco en llamadas con esa configuración).
- **Aviso de pista rota**: `SongModel.notices` (stream) emite al saltar una pista fallida; el
  `Tabnavigator` lo muestra como snackbar en la raíz.
- **Búsqueda global**: `SearchPage` busca en el catálogo local mientras se escribe, agrupando
  Temas / Artistas / Álbumes / Canciones (con "Ver las N"); la barra del Inicio la abre al tocar.
- Fuera de alcance por decisión del usuario: sincronización con cuenta (el login se retirará) y
  pruebas en iOS.
- Evidencia: `evidence/develop/31-cola.png`, `32-busqueda.png`, `33-descargas-administrar.png`,
  `34-aviso-pista-rota.png`, `35-temporizador.png`.

## 14. Pulido visual, segunda ronda (2026-12-24)

- **Favoritas** rehecha con el lenguaje de Biblioteca: encabezado, resumen (canciones · duración),
  filtro local, Reproducir / Aleatorio y estado vacío sobrio. Se quita el bloque de inicio de
  sesión que vivía en esa pestaña (la cuenta se retirará).
- **Listas**: encabezado y estado vacío iguales, portada con `CoverArt` y menú en muted.
- **Ajustes** agrupados en tarjetas: Apariencia (modo oscuro, color de acento con el azul marcado,
  tipografía), Reproducción (temporizador activo con cancelar, auriculares/llamadas), Descargas
  (resumen y "Borrar todas" con confirmación) y Acerca de.
- **Esqueletos de carga** (`lib/ui/widgets/skeleton.dart`, sin dependencias) en Inicio y Biblioteca
  en lugar de "Cargando…"; el puente de arranque (`after_fist_layout`) muestra el logo sobre el
  fondo de marca en vez de texto.
- **Transición del reproductor**: la miniatura abre el reproductor deslizando desde abajo
  (`SlideUpRouteBuilder`) con `Hero` en la portada.
- **Inicio**: los accesos rápidos ya no duplican pestañas (Favoritas, Listas); ahora son
  Aleatorio, Descargadas (pestaña de Biblioteca) y Recientes.
- **Modo claro** revisado: barra inferior blanca con el acento, píldora del tab activo con el
  acento; todo lo nuevo usa `AppPalette.*Of(context)`.
- No se añadió "Canciones populares" en artista: no hay conteo de reproducciones en el catálogo.
- Evidencia: `evidence/develop/36-inicio-accesos.png`, `37-favoritas.png`, `38-listas.png`,
  `39-ajustes.png`, `40-inicio-claro.png`, `41-favoritas-claro.png`.

## 15. Paleta de marca naranja (2026-12-24)

Decisión del usuario: propuesta A. `AppPalette` deja el navy genérico y toma colores del logo:
- **Oscuro**: carbón cálido `#17151A`, superficies `#201D23` / `#2A262E`, acento `#F26B1D`
  (naranja de la clave) con `#FFA66B` para textos e iconos, verde `#7CB342` solo para
  "descargado", texto `#F3EEE8`, gris `#A49C96`.
- **Claro**: fondo crema `#FBF7F0` (el del logo), superficies blancas, acento `#E25A0E`, texto
  `#1D1A1F`, grises cálidos; barra inferior blanca con el acento.
- `ThemeModel`: el acento predeterminado es `AppPalette.brandSwatch` (un `MaterialColor` del
  naranja). La preferencia pasa a `kThemeColorIndex2` (-1 = marca), de modo que quien tenía el
  azul Material guardado ve la marca; los demás acentos de `Colors.primaries` siguen disponibles
  en Ajustes, con el de marca primero.
- Splash y `windowBackground` en `#17151A`; notificación de reproducción con el acento.
- Ajustes: cada fila lleva un icono con su propio color sobre un círculo tenue (pedido del
  usuario), y "Color de acento" marca el naranja.
- Evidencia: `42-inicio-naranja.png`, `43-biblioteca-naranja.png`, `44-reproductor-naranja.png`,
  `45-ajustes-naranja.png`, `46-ajustes-claro-naranja.png`, `47-inicio-claro-naranja.png`,
  `48-biblioteca-claro-naranja.png`.

## 16. Mejoras funcionales, segunda ronda (2026-12-24)

- **Seguir escuchando**: `SongModel` guarda la cola (JSON), la pista, la posición (cada 5 s y al
  pausar/parar) y la duración. Al abrir la app el mini reproductor muestra la última pista en
  pausa y el primer play retoma donde se quedó (`AudioEngine.setQueue(initialPosition:)`).
  Claves `kLastQueue*`; cualquier dato ilegible se ignora.
- **Velocidad de reproducción** 0.75× / 1× / 1.25× / 1.5× en el menú del reproductor, persistida
  (`kPlaybackSpeed`) y reaplicada al cargar la cola.
- **Caché del catálogo** (`lib/model/catalog_cache.dart`): las cuatro respuestas crudas se
  guardan en `catalog_cache.json`. Al arrancar se pinta desde disco y se refresca por detrás;
  si la red falla con datos en pantalla, `HomeModel.offline = true` y no se entra en error.
  Inicio muestra un banner "Sin conexión · catálogo guardado · actualizado hace N" con
  Reintentar.
- **Descargar todo** (`DownloadAllButton`) en Biblioteca › Canciones, listas (Recientes, artista,
  temas) y álbumes: confirma cuántas faltan, descarga con `downloadMany` y resume el
  resultado. **Solo con wifi** (activado por defecto, `connectivity_plus`) en General › Descargas;
  si no hay wifi, las descargas individuales y en lote avisan con un snackbar
  (`DownloadBlocked`).
- **Disclaimer de primer uso** rehecho: logo, tres tarjetas cortas (gratis y sin ánimo de lucro,
  no alojamos el audio, cómo reportar) y un solo botón "Entendido, empezar". Sin PageView ni
  textos desbordados.
- **Código muerto**: fuera `utils/theme.dart`, `user_library.dart`, `artists_carousel.dart`,
  `for_you_carousel.dart`. `artist_page`/`item_author` siguen porque `artist_full_page` (ruta
  viva) los usa.
- **Tests**: 90 en verde; nuevos `song_model_session_test`, `catalog_cache_test` (incluye
  HomeModel con red simulada), descargas con wifi, y smoke tests de Disclaimer y Ajustes.
- Evidencia: `49-disclaimer.png`, `50-seguir-escuchando.png`, `51-velocidad.png`,
  `52-descargar-todo.png`, `53-sin-conexion.png`, `54-descarga-bloqueada-wifi.png`,
  `55-ajustes-solo-wifi.png`.
- Pendiente para otra ronda: deep links para compartir, Android Auto / widget, importar
  archivos locales.

## 17. Archivos locales (2026-12-24)

- Nueva pestaña **Locales** en Biblioteca (Android): "Importar archivos" abre el selector del
  sistema (`file_picker`, sin permisos de almacenamiento), copia los audios a
  `<documentos>/local/` y los registra como `Song` con `sourcetype = 'local'`, id estable
  `local-<hash>`, título a partir del nombre del archivo y autor "Archivo local"; `url` es la
  URI `file://`, así que el motor los reproduce sin cambios. Duplicados (mismo nombre y tamaño)
  se saltan; `load()` descarta los que ya no existen.
- Lista con Reproducir / Aleatorio y modo Administrar para quitar varios (el archivo original del
  teléfono no se toca). Los locales muestran un icono de tarjeta en vez de la nube de descarga,
  también en el reproductor. Resumen y "Borrar todos" en General › Descargas.
- Los locales entran en favoritas, listas y la cola como cualquier otra canción; no aparecen en la
  búsqueda del catálogo (es del backend).
- Tests: 100 en verde (`local_songs_model_test` con selector inyectado).
- Evidencia: `56-locales-vacio.png`, `57-locales-lista.png`, `58-reproductor-local.png`,
  `59-ajustes-locales.png`.

## 18. Información y Novedades (2026-12-24)

- **Información de la app** con el lenguaje de Ajustes: cabecera con logo, nombre, lema y chip de
  versión (toca para ver Novedades); grupos LA APP (Novedades, Disclaimer, Calificar), AUTOR (más
  apps, Telegram, Instagram) y AGRADECIMIENTOS. Los textos largos ya no abren diálogos: se
  despliegan dentro de la fila con animación. Se corrigió "asociadosy" en el disclaimer.
- **Novedades**: el Markdown del `CHANGELOG.md` se muestra en una tarjeta con la tipografía del
  tema y los encabezados de versión en el acento; estado vacío "Sin novedades registradas".
- `SettingsGroup` y `LeadIcon` pasan a `lib/ui/widgets/settings_group.dart`, compartidos por
  Ajustes e Información. Fuera `header_text.dart` y `list_cell.dart` (sin usos).
- Pendiente de contenido (no de código): el `CHANGELOG.md` remoto sigue en inglés y termina en
  3.4.1 (2021); la app va en 3.6.0. Conviene actualizarlo en `main` con las rondas de este plan.
- Evidencia: `60-informacion.png`, `61-informacion-disclaimer.png`, `62-novedades.png`,
  `63-informacion-claro.png`.

## 19. Temporizador, auriculares y menú del reproductor (2026-12-24)

- **Temporizador de apagado** accesible desde dos sitios con la misma hoja inferior
  (`SleepTimerSheet`: 15, 30, 45 min, 1 h y Cancelar). En Ajustes la fila se puede tocar y, mientras
  corre, muestra el restante con Cancelar. En el reproductor hay un botón propio de reloj; mientras
  corre pasa a luna con el tiempo en el acento.
- **Menú ⋮ del reproductor** queda solo con la velocidad.
- **Pausar al quitar los auriculares** es ahora un interruptor real (`kPauseOnUnplug`, por defecto
  activo). Para que fuera opcional, `JustAudioEngine` deja de delegar en `handleInterruptions` de
  just_audio y escucha él la sesión: `becomingNoisy` pausa solo si el ajuste está activo; las
  interrupciones (llamadas, avisos) pausan o bajan el volumen y se retoma al terminar.
- **Información**: fuera la fila "Novedades de esta versión", que ya está en General. El chip de
  versión sigue abriendo Novedades.
- Evidencia: `64-ajustes-temporizador.png` … `68-informacion-sin-novedades.png`.
