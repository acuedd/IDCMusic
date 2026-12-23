# 11. Rediseño de Inicio, "Ver todos los álbumes" y nueva vista de Artistas

Estado: propuesta (sin implementar) · Fecha: 2026-12-22
Mockup: [`mockups/home-redesign.html`](mockups/home-redesign.html). Ábrelo en el navegador; los números ①–⑯ y las letras A–E de este documento son los mismos que aparecen en el mockup.

## 1. Objetivo

- Que **Inicio** sirva para empezar a escuchar en un toque y para descubrir el catálogo. Hoy es una lista con todas las canciones.
- Que **"Ver todos"** permita encontrar un álbum por fecha, por nombre o por autor, en lugar de una cuadrícula plana.
- Añadir **Artistas** (autor, coro o intérprete) como forma de explorar, **derivada de `fullname`**. No existe esa entidad en el backend.
- Restricciones: sin cambios de backend, offline-first, Material 3 oscuro, acento configurable, Lato, español, mini reproductor y las 4 pestañas actuales (Inicio, Favoritas, Listas, General).

## 2. Problemas de la vista actual

| # | Problema | Dónde |
|---|----------|-------|
| A | "Para ti" no tiene nada de personal: recibe **todas** las canciones del Home y las pinta en una lista sin reciclado (`shrinkWrap` y `NeverScrollableScrollPhysics`). Con cientos de canciones se construyen cientos de `SongTile` de una vez y el scroll de Inicio no termina. | `principal_screen.dart:146`, `for_you_carousel.dart:24-29` |
| B | El carrusel recibe todas las colecciones sin filtrar ni ordenar, así que aparece el "Álbum vacío". `release_date` se lee pero no se usa en ningún sitio. | `principal_screen.dart:145`, `album_carousel.dart:29-36`, `collections_model.dart:23,40` |
| C | Sin `path_image` todas las portadas son el mismo logo (placeholder) y los álbumes no se distinguen (captura `evidence/v01/01-home.png`). | `item_collection.dart:26-27`, `functions.dart:5-25` |
| D | No hay forma de explorar por autor ni por tema. `fullname` y `tags` solo se usan para buscar coincidencias de texto. | `songs_model.dart:30,85-93`, `principal_screen.dart:150-152` |
| E | El contador junto a "Para ti" no dice qué cuenta. | `for_you_carousel.dart:20` |
| F | "Ver todos" vuelve a pedir las colecciones (`CollectionsBloc`) aunque ya están en `HomeData`, y las muestra en una cuadrícula de 2 columnas sin orden, sin agrupar y sin número de canciones. | `collections_carousel.dart:22-23,47-58`, `catalog_blocs.dart:69-83` |
| G | La tarjeta de álbum solo muestra nombre y autor, sin número de canciones ni año. | `item_collection.dart:32-45` |
| H | La búsqueda devuelve álbumes y canciones, pero no artistas. | `principal_screen.dart:150-181` |

## 3. Propuesta por pantalla

### 3.1 Inicio (propuesta)

De arriba abajo:

1. **① Encabezado**: saludo según la hora y "IDC Music". El disco giratorio (`RotateRecord`) se queda. El buscador pasa a decir *"Buscar canción, artista, álbum o tema"*, y sus resultados añaden una sección **Artistas** (H).
2. **② Accesos rápidos** (3 tarjetas): *Aleatorio* (cola mezclada con todo el catálogo), *Favoritas* (conteo de `FavoritesCubit`) y *Mis listas* (conteo de `PlaylistsCubit`).
3. **③ Temas**: chips con los `tags` más frecuentes (máximo 8). Al tocar uno se abre la lista de canciones de ese tema, que sirve para preparar un culto: Santa Cena, Navidad, Bautismo.
4. **④ Novedades**: álbumes **no vacíos** ordenados por `release_date`, del más reciente al más antiguo, con "Artista · N" debajo. "Ver todo" abre Biblioteca en la pestaña Álbumes (B, G).
5. **⑤ Artistas**: los 8 artistas con más canciones, como avatares **circulares** (los álbumes son cuadrados, así no se confunden). "Ver todo" abre Biblioteca en la pestaña Artistas.
6. **⑥ Descubre hoy**: 8 canciones mezcladas con la fecha del día como semilla, así no cambian en cada recarga ni en cada rebuild. Debajo, el botón "Ver las N canciones" abre Biblioteca en la pestaña Canciones. Esto corrige A y E.
7. **⑦ Portada generada**: si no hay `path_image`, un degradado cuyo color depende del `id` (siempre el mismo para un álbum) y las iniciales del álbum. Vale para toda la app (C).

Las secciones vacías se ocultan: sin tags no aparece Temas, y con menos de 2 artistas no aparece Artistas.

### 3.2 "Ver todos": pantalla Biblioteca con pestañas

- **⑧** Una sola pantalla `LibraryPage` con `TabBar`: **Álbumes · Artistas · Canciones**, cada pestaña con su conteo. Así se evita una quinta pestaña inferior y el patrón sirve para los tres "ver todo".
- **⑨** Pestaña Álbumes con tres órdenes en chips:
  - **Recientes**: agrupa por año de `release_date`; "Sin fecha" va al final.
  - **A–Z**.
  - **Por artista**: agrupa por autor.

  El orden elegido se recuerda en memoria mientras dure la sesión.
- **⑩** Cada tarjeta muestra artista, N canciones y la duración total (solo si `duration` se puede leer). Los álbumes vacíos se muestran al final, atenuados y con la marca "Sin canciones", para no esconder catálogo que alguien está cargando.
- La pestaña Canciones es una lista A–Z con `ListView.builder` (perezosa) y un filtro por tema.

### 3.3 Artistas (pestaña de Biblioteca)

- **⑪** Filtro de texto local y dos órdenes: A–Z o Más canciones.
- **⑫** Cada fila muestra un avatar (iniciales, o la portada del primer álbum si tiene imagen), "N canciones · M álbumes · aparece en K" y un chevron. Las canciones sin `fullname` se agrupan en **"Sin autor"**, al final.
- **⑬** Encabezados por letra e índice alfabético lateral, con acentos normalizados (Á cuenta como A; lo que no es letra va a "#").

### 3.4 Detalle de artista (pantalla nueva)

- **⑭** Cabecera con un collage de hasta 4 portadas de sus álbumes y un degradado hacia el fondo. Debajo: nombre, "N canciones · M álbumes · duración" y los botones **Reproducir / Aleatorio**, igual que en `AlbumPage` (`album_page.dart:90,106`).
- **⑮** **Álbumes**: colecciones cuyo `Collection.fullname` coincide con el artista, de la más reciente a la más antigua. **Aparece en**: álbumes de otro autor que contienen canciones con este `fullname`.
- **⑯** **Canciones**: ordenadas por álbum y luego por título, con chips de los temas del artista. Se muestran 5 y el resto tras "Ver las N". Al reproducir, la cola es la lista filtrada.

El mini reproductor sigue visible porque Biblioteca y Detalle se apilan dentro de la pestaña Inicio.

### 3.5 Descargadas (detrás de `Features.downloads`, ⑰–㉑)

Hoy la app **no descarga nada**. El `DownloadModel` del código original era un esqueleto (su URL de descarga era un texto fijo) y la pestaña Descargas se retiró en v0.1. Esta sección diseña la función desde cero, detrás de la bandera `Features.downloads` en `lib/utils/features.dart`, apagada por defecto y encendible con `--dart-define=ENABLE_DOWNLOADS=true`. Con la bandera apagada no aparece ninguna pestaña ni botón de descarga, y el código queda fuera del binario.

- **⑰** Cuarta pestaña de Biblioteca, **Descargadas**, con su conteo.
- **⑱** **Buscar en descargadas**: reutiliza `Song.matches` (título, autor, álbum y temas) pero solo sobre las canciones con archivo local. Es la única búsqueda que funciona sin red, y por eso va dentro de la pestaña y no en el buscador general.
- **⑲** Resumen de almacenamiento: N canciones y MB reales (suma de tamaños de archivo) y **Administrar** para seleccionar varias, borrar o vaciar todo.
- **⑳** Agrupadas por álbum con "N de M" y **Descargar álbum** para completarlo; órdenes alternativos A–Z y Recientes (fecha de descarga). Descargar o quitar también vive en el menú de mantener presionada una canción (junto a "Agregar a lista") y en la cabecera de `AlbumPage`.
- **㉑** Fila en progreso con porcentaje y cancelar. La marca ✓ se muestra en Inicio, álbumes y listas, y el reproductor abre el archivo local cuando existe, con la nota "sin conexión" en el mini reproductor.
- Sin red y sin descargas, la pestaña muestra un estado vacío que explica cómo descargar.

## 4. Cómo se deriva todo desde `HomeData`

`HomeBloc` ya carga `collections` y `songs` en paralelo (`catalog_blocs.dart:43-50`). Se propone un **índice en memoria, puro e inmutable** (`CatalogIndex`) que se construye **una sola vez** cuando llega `RequestLoaded(HomeData)`. Todas las vistas lo leen; ninguna vuelve a llamar al backend.

```mermaid
flowchart LR
  API[(Backend<br/>songs + collections)] --> HB[HomeBloc]
  HB -->|RequestLoaded| HD[HomeData<br/>collections, songs]
  HD --> CI[CatalogIndex.build<br/>puro, O de n]
  CI --> SBC[songsByCollection<br/>id_collection → canciones]
  CI --> ART[artists<br/>clave normalizada → Artist]
  CI --> TAGS[topTags<br/>name_tag → canciones]
  CI --> REC[recentAlbums<br/>no vacíos, por release_date]
  CI --> DAY[dailyPicks<br/>semilla = fecha]
  FAV[FavoritesCubit] --> HOME
  PL[PlaylistsCubit] --> HOME
  SBC --> HOME[Inicio]
  ART --> HOME
  TAGS --> HOME
  REC --> HOME
  DAY --> HOME
  SBC --> LIB[Biblioteca<br/>Álbumes · Artistas · Canciones]
  ART --> LIB
  ART --> AP[ArtistPage]
  SBC --> AP
```

**Reglas de derivación** (todas en el cliente; con un catálogo de cientos de canciones, una pasada O(n) cuesta menos de 1 ms):

- **Clave de artista**: `fullname` sin espacios al inicio ni al final, con los espacios internos colapsados, en minúsculas y sin diacríticos. El **nombre visible** es la variante más frecuente, para que "Coro IDC" y "coro idc " cuenten como el mismo artista. Si `fullname` viene vacío, la clave es "Sin autor".
- **Artist** guarda `name`, `songs` (agrupadas por la clave de `Song.fullname`), `albums` (colecciones cuya clave de `Collection.fullname` coincide) y `appearsOn` (colecciones con al menos una canción del artista cuyo autor es otro).
- **Conteos de álbum**: `songsByCollection[c.id].length` (`Song.id_collection`). Un álbum es vacío cuando ese conteo es 0.
- **Orden por fecha**: se interpreta `release_date` de forma tolerante (`yyyy-mm-dd`, `yyyy` o vacío). Si no se puede leer, el álbum va a "Sin fecha" y conserva el orden del servidor.
- **Temas**: se cuentan los `Tag.name_tag` y se toman los 8 más frecuentes, ignorando los que tienen menos de 2 canciones.
- **Descubre hoy**: `Random(seed: yyyymmdd)` sobre las canciones, quedándose con las 8 primeras.
- **Duración**: se suma `duration` solo si todas las canciones del grupo traen un valor que se pueda leer. Si falta alguna, no se muestra.
- **Búsqueda**: se suma `artists.where(name contiene q)` a lo que ya hace `principal_screen.dart:150-152`.


### 4.1 Descargas: estado local, no derivado de `HomeData`

A diferencia del resto, lo descargado no se calcula desde el catálogo: es estado del dispositivo. Un `DownloadsCubit` (mismo patrón que `PlaylistsCubit`) guarda en `shared_preferences` la lista `downloads_v1` de `{songId, fileName, bytes, downloadedAt}` más una copia del `Song` para poder mostrarlo sin red. Un `DownloadService` escribe el archivo con `http` en `getApplicationDocumentsDirectory()/downloads/<songId>.mp3` (`path_provider`), reporta progreso y permite cancelar. Al arrancar se reconcilia la lista con los archivos que existen de verdad: lo que falte en disco se quita de la lista. `JustAudioEngine._source` usa `AudioSource.file` cuando el cubit tiene archivo para esa canción y `AudioSource.uri` si no.

## 5. Impacto en blocs y widgets

**Crear**

| Archivo | Responsabilidad |
|---------|-----------------|
| `lib/bloc/catalog/catalog_index.dart` | `CatalogIndex`, `Artist` y la normalización de claves. Dart puro, sin Flutter, con pruebas unitarias. |
| `lib/player/ui/widgets/generated_cover.dart` | Portada de respaldo: degradado según el hash del `id` más iniciales. La usan `Utils.image` o los widgets de portada. |
| `lib/player/ui/widgets/artist_avatar.dart` y `artist_carousel.dart` | Avatar circular y la fila de artistas de Inicio. |
| `lib/player/ui/widgets/quick_actions.dart`, `topic_chips.dart` | Secciones ② y ③ de Inicio. |
| `lib/player/ui/screens/library_page.dart` | Biblioteca con las 3 pestañas, órdenes y agrupaciones (⑧–⑬). |
| `lib/player/ui/screens/artist_page.dart` | Detalle de artista (⑭–⑯). |
| `lib/player/ui/screens/topic_page.dart` (opcional) | Lista de canciones de un tema. Puede ser la pestaña Canciones con un filtro. |
| `lib/utils/features.dart` | **Ya creado.** `Features.downloads`, constante de compilación, apagada por defecto. |
| `lib/bloc/downloads/downloads_cubit.dart`, `lib/player/audio/download_service.dart` | Solo con la bandera: lista persistida de descargas, progreso, cancelación, reconciliación con disco y borrado. |
| `lib/player/ui/screens/tab/downloads_tab.dart` | Pestaña Descargadas (⑰–㉑) con búsqueda local y Administrar. |
| `test/catalog_index_test.dart` | Normalización, "Sin autor", "aparece en", álbumes vacíos, fechas inválidas y semilla diaria. |

**Modificar**

| Archivo | Cambio |
|---------|--------|
| `lib/bloc/catalog/catalog_blocs.dart` | `HomeData` expone `CatalogIndex index`, construido una vez en `_onRequested`. `CollectionsBloc` pasa a ser opcional o se retira. |
| `lib/player/ui/screens/tab/principal_screen.dart` | `_body` compone las nuevas secciones y la búsqueda añade Artistas. |
| `lib/player/ui/widgets/for_you_carousel.dart` | Recibe solo 8 canciones (Descubre hoy). Se elimina el render de todo el catálogo. |
| `lib/player/ui/widgets/album_carousel.dart`, `item_collection.dart` | Título configurable, subtítulo "Artista · N", portada generada y navegación a Biblioteca. |
| `lib/player/ui/screens/collections_carousel.dart` | Se sustituye por `LibraryPage`, o queda como envoltorio que la abre en la pestaña Álbumes. |
| `lib/utils/routes.dart` | `allCollections` apunta a `LibraryPage(initialTab: albums)`. Se añaden rutas para artistas y canciones si hacen falta. |
| `lib/player/audio/just_audio_engine.dart` | Solo con la bandera: `AudioSource.file` cuando existe el archivo local. |
| `lib/player/ui/widgets/songItem.dart`, `album_page.dart` | Solo con la bandera: opción Descargar / Quitar descarga, marca ✓ y "Descargar álbum". |
| `pubspec.yaml` | Solo con la bandera: `path_provider` (y `http` ya está). Sin paquete de descargas en segundo plano en la primera versión. |
| `lib/utils/functions.dart` | `Utils.image` usa `GeneratedCover` como `errorBuilder` y placeholder cuando la URL viene vacía. |

`AlbumPage` y `AlbumSongsBloc` pueden quedarse tal cual. Como mejora opcional, `AlbumPage` puede pintar primero `index.songsByCollection[id]` mientras refresca.

## 6. Riesgos

1. **`fetchSongs()` sin filtros puede no devolver todo el catálogo.** Si el backend pagina o limita, los conteos y los artistas salen incompletos. Antes de empezar, comprobar con el mock y con producción que `songs` sin parámetros trae todo. Si no, la mitigación es usar `fetchSongs(nameAuthor:)`, que ya existe en `idc_api.dart:20-39`, solo en el detalle de artista.
2. **`fullname` es texto libre.** "Coro IDC y Jóvenes" sale como un artista distinto, y no se intenta separar nombres. Las variantes de mayúsculas y espacios sí se unifican.
3. **Falta de coherencia entre `Collection.fullname` y `Song.fullname`.** Un álbum del coro con solistas reparte sus canciones entre varios artistas. "Aparece en" cubre ese caso, pero los conteos pueden extrañar al principio.
4. **Formato de `release_date` desconocido.** Hay que leerlo de forma tolerante, mandar a "Sin fecha" lo que no se entienda y no romper el orden.
5. **Rendimiento.** El índice se construye una vez por carga, no en cada `build`. Las listas largas deben usar `ListView.builder` o slivers y nunca `shrinkWrap` con todo el catálogo.
6. **Descargas.** El backend no indica qué canciones se pueden descargar ni hay permiso explícito para guardar copias; hay que acordarlo con la iglesia antes de encender la bandera. Además las URLs de `path` pasan hoy por un anti-bot que puede rechazar la descarga directa, igual que rechaza al cliente de la API. La descarga se detiene si la app pasa a segundo plano (sin `flutter_downloader` en la primera versión), y hay que vigilar el espacio en disco y la limpieza al desinstalar (los documentos de la app se borran solos).
7. **Alcance.** Inicio crece en secciones. Por eso se ocultan las vacías y Descubre hoy queda limitado a 8 canciones.

## 7. Plan en 4 bloques pequeños

**Bloque 1: índice y nuevo Inicio.** El de más valor y menos riesgo.

- `CatalogIndex` con pruebas.
- `GeneratedCover`.
- Inicio con ①–⑦: Novedades sin vacíos, Artistas en carrusel (de momento sin navegación, o hacia un detalle provisional), Temas, accesos rápidos y Descubre hoy limitado a 8.
- Arreglo de A y E.
- Criterio de salida: Inicio con 300 canciones de prueba hace scroll fluido y nunca muestra "Álbum vacío".

**Bloque 2: Biblioteca.**

- `LibraryPage` con las pestañas Álbumes (⑨–⑩), Artistas (⑪–⑬) y Canciones.
- La ruta `allCollections` apunta a la nueva pantalla.
- Retirar el doble fetch de `CollectionsBloc` (F).
- Criterio de salida: los tres órdenes funcionan y los conteos coinciden con `CatalogIndex` en las pruebas.

**Bloque 3: Detalle de artista y búsqueda.**

- `ArtistPage` (⑭–⑯) con Reproducir/Aleatorio.
- La búsqueda incluye artistas (H).
- La navegación desde los avatares de Inicio y de Biblioteca lleva al detalle.
- Criterio de salida: la cola que se reproduce desde el detalle es exactamente la lista mostrada y el mini reproductor sigue visible.

**Bloque 4: Descargas, detrás de `Features.downloads`.** Solo cuando se confirme el permiso y que las URLs de audio se pueden descargar.

- `DownloadsCubit` y `DownloadService` con pruebas (progreso, cancelación, reconciliación con disco).
- Pestaña Descargadas con búsqueda local, resumen de almacenamiento y Administrar.
- Descargar / Quitar en el menú de la canción y en `AlbumPage`; `AudioSource.file` en el motor.
- Criterio de salida: en modo avión, Biblioteca → Descargadas lista y reproduce lo descargado, la búsqueda encuentra por título, autor, álbum y tema, y con la bandera apagada el binario no contiene ninguna pantalla ni botón de descarga.
