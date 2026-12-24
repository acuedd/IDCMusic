# Práctica coral para pistas «Vox Estudio»

Rama `feature/practica-coral` (desde `origin/develop` 258bc89). Versión objetivo: `3.9.0+52`.
Mockup aprobado: https://claude.ai/artifact/EjQYnW6faREWbmMuxPikCC (3 pantallas: Biblioteca,
Modo práctica coral, Cómo se clasifica).

## Contexto (datos reales del API, 2026-12-23)

- Operación `songs` → 784 pistas. **No hay campo descripción.**
- 62 pistas son «vox estudio»: `title_resource` sigue el patrón `<Voz> vox estudio - <Canto>`
  (ej. `Soprano 1 vox estudio - Quiero Cantar`, `Melodía contralto vox estudio - Vine a adorarte`,
  `Baritono vox estudio - Cerca de ti`, `Bajo 1 vox estudio - Jesucrito conmigo va`).
- `name_collection` casi siempre es `<Canto> - Vox estudio` (13 cantos, 3 sin sufijo: «Solo en Jesús»,
  «Soy la luz del mundo»…). Todas de «Ministerio Proskuneo». `duration` viene vacío en estas pistas.
- Títulos con erratas y variantes de acento (`Un día ire` / `Un día iré`, `Ven adorar`, `Jesucrito`):
  **la unificación se hace por el nombre del canto tras el guion, normalizado** (minúsculas, sin acentos,
  espacios colapsados). Un álbum puede contener varios cantos, así que `id_collection` NO es la clave;
  solo sirve para elegir el nombre bonito del canto. Verificado con el catálogo real: agrupar por nombre
  normalizado da los mismos 13 cantos (`un dia ire` junta las 4 voces).
- Voces vistas: Soprano, Soprano 1, Soprano 2, Contralto, Tenor, Tenor 1, Tenor 2, Baritono, Bajo, Bajo 1,
  Melodía, Melodia, Melodía 2, Melodía contralto.

## Alcance

### A. Modelo y clasificación (`lib/model/choral_practice.dart` + cambios mínimos en `Song`)

1. `Song` gana `idCollection` (dynamic, JSON `id_collection`): leerlo en `Song.fromJsonMap`, escribirlo
   en `toJson`, y mapearlo en `lib/utils/functions.dart` (donde hoy se copian `name_collection`, `tags`…).
   La caché `catalog_cache.json` vieja sin el campo sigue cargando (campo null).
2. `ChoralTrack.parse(Song)` → `null` si no es vox estudio; si lo es: `voice` (texto antes de la marca,
   normalizado: «Melodia»→«Melodía», «Baritono»→«Barítono», trim), `songTitle` (texto tras el guion),
   `voiceGroup` (`soprano|contralto|tenor|baritono|bajo|melodia|otra`) y `voiceOrder` para ordenar
   Soprano → Contralto → Tenor → Barítono → Bajo → Melodía → otra, y dentro del grupo por número.
   Regex sin acentos ni mayúsculas: marca = `vo[xz]\s*(estudio|studio)` o `box\s*(estudio|studio)`;
   separador = ` - `, ` – `, ` — ` (con o sin espacios alrededor). Si no hay separador pero sí marca,
   `songTitle` = `name_collection` sin el sufijo.
3. `ChoralSong` = canto unificado: `key` = `normalize(songTitle)` (usar `normalize` de
   `lib/model/search_index.dart` si sirve: minúsculas, sin acentos, espacios colapsados). `title`: si el
   `name_collection` de la mayoría de sus pistas, sin el sufijo ` - Vox estudio`, normaliza igual que la
   clave, usar ese nombre (bien escrito, p. ej. «Un día iré», «Ven a adorar»); si no, el `songTitle` crudo
   más frecuente con la primera letra en mayúscula. `author`, `pic` de la primera pista, `tracks`
   ordenadas por `voiceOrder`. `ChoralSongs.group(List<Song>) → List<ChoralSong>` ordenados por título.
   Dos pistas con el mismo nombre de canto en álbumes distintos se unifican igualmente.
4. `Song.isChoralPractice` (extensión o getter cacheado) para usar en filtros y etiquetas.

### B. Biblioteca y navegación

5. Lista inteligente `SmartList(id: 'choral-practice', title: 'Práctica coral', subtitle:
   'Pistas Vox Estudio por canto')` en `SmartLists.build`, con TODAS las pistas vox estudio del catálogo
   (no solo las escuchadas). Al abrirla (`playlists_page.dart` → detalle), mostrar **una fila por canto**
   (`ChoralSong`): título, «N voces», chips de voces; tocar abre el modo práctica con la primera voz.
   Un botón/`PopupMenu` «Ver pistas sueltas» muestra la lista plana clásica.
6. ~~`SongListFilter` muestra un chip «Práctica coral»~~ — **cambio (ronda 2):** las pistas Vox Estudio son
   otra clasificación y no entran en la navegación ni en la reproducción normal: `Catalog.songs` solo trae
   las normales (`choralSongs` / `allSongs` aparte), así que el chip no tiene nada que filtrar en las listas
   normales y se quitó. `SongFilters.choral` queda en el modelo (sin UI) y `applySongFilters` lo respeta.
   Se llega a las corales solo por «Práctica coral», un enlace compartido a una pista coral (abre el modo
   práctica) o una lista propia/compartida que ya las tenga.
7. En las filas de canción (`songItem.dart` o donde se pinte la fila del catálogo) una etiqueta pequeña
   «PRÁCTICA CORAL» en naranja de marca (`AppPalette.accent` / `accentOn` sobre fondo `#3A2415`) cuando
   `isChoralPractice`; el subtítulo muestra `voice · songTitle` en lugar del título crudo. **El título
   crudo de la pista no se modifica en el modelo** (descargas, historial, favoritos siguen usando
   `songid`/`title`).
8. `SongActionsSheet`: si la canción es vox estudio, acción «Practicar (modo coral)» y «Cambiar de voz…»
   (submenú con las otras voces del mismo canto, desde `Catalog`).

### C. Modo práctica coral (`lib/ui/page/choral_practice_page.dart` + `lib/model/choral_practice_model.dart`)

Pantalla completa (no sheet), abierta desde la lista unificada, el `SongActionsSheet` y un botón
«Practicar» en `player_page.dart` (`_TopBar` o junto a `_SpeedMenu`) visible solo para pistas vox estudio.
Reutiliza `SongModel` (cola, play/pause, seek, `setSpeed`, `skipBack/skipForward` ±10 s) y `LyricsCard`.

9. **Selector de voz**: chips con las voces del canto (`ChoralSong.tracks`). Cambiar de voz:
   guardar `position`, `setQueue([pista nueva])` (o `insertInQueue` + `playAt`), `seek(position)`,
   mantener play/pause. Guarda la voz preferida por canto en `SharedPreferences`
   (`choral.voice.<key>`) y la última voz usada global (`choral.lastVoiceGroup`) para preseleccionar en
   otros cantos («si canto Tenor, abre Tenor»).
10. **Secciones y bucle A–B**: `ChoralPracticeModel` mantiene `loopA`, `loopB` (Duration?) y una lista
    de `Section(name, start, end)` por canto, persistida en `SharedPreferences` (`choral.sections.<key>`,
    JSON). UI: botones «A» y «B» fijan los puntos en la posición actual; chip «Guardar como sección»
    pide nombre (Intro, Estrofa 1, Coro… con sugerencias); chips de secciones existentes aplican su A–B;
    long-press borra. Barra de progreso con marcadores A/B. Cuando hay bucle activo y `position >= B`,
    el modelo hace `seek(A)`; con `repeat` (1–10, por defecto 3) cuenta las vueltas y al terminar pausa;
    `pauseBetween` (0 o 2 s, por defecto 2): pausa breve antes de cada vuelta (Timer; cancelar al
    salir). Escucha `SongModel` con `addListener`, sin timers de polling.
11. **Velocidad**: reutilizar `speed_sheet.dart`/`SongModel.setSpeed` con pasos de 0.05 (0.5–1.5).
12. **Tono (semitonos)**: `AudioEngine.setPitch(double)` nuevo en la interfaz; `JustAudioEngine` lo
    implementa con `_player.setPitch(pow(2, semitonos/12))` (just_audio ≥0.10, Android). Si la
    plataforma no lo soporta (iOS, `UnsupportedError`/`PlatformException`), el control se deshabilita
    con texto «No disponible en este dispositivo». Rango −6…+6, por defecto 0; no se persiste; al salir
    del modo práctica se restaura 0 y la velocidad previa.
13. **Cuenta de entrada**: botón «Cuenta 1-2-3-4»: antes de reproducir desde A, muestra 4 pulsos
    (1 s cada uno con velocidad 1×, escalados por la velocidad) con háptica (`utils/haptics.dart`) y
    número grande en pantalla; luego `seek(A)` + `play()`. Sin audio de clic (no hay asset).
14. **Letra**: `LyricsCard` del reproductor dentro de la página (misma `future` de anotaciones).
15. **Transporte**: −10 / A / Play-Pausa / B / +10 (los `skipStep` de `SongModel`).
16. Botón «Mis notas» (`SongNotesSheet`) en la barra superior.

Fuera de alcance (se dice en el PR): «Grabarme» (micrófono) y «Nota inicial» (generar tono).

### D. Ajustes y versión

17. Ajuste «Agrupar pistas Vox Estudio por canto» (bool, por defecto true, `SharedPreferences`
    `choral.groupByCanto`) en `settings_page.dart`, sección de biblioteca/reproducción. Cuando está
    apagado, la lista «Práctica coral» muestra pistas sueltas y no se agrupan en búsqueda.
18. `pubspec.yaml` → `3.9.0+52`. Entrada en el changelog/Novedades local si la app tiene uno
    (`changelog_model.dart` / `feature_tour_page.dart`: seguir la convención existente).

## Criterios de aceptación

- AC1 `ChoralTrack.parse` reconoce los 14 títulos de ejemplo de arriba y devuelve voz/grupo/orden
  correctos; devuelve null para «Con la frente en alto», «Me has llamado a lo más alto (Call me
  higher)», «Vamos a cantar».
- AC2 `ChoralSongs.group` sobre un fixture con las 62 pistas reales (ids 741–803, ver
  `test/fixtures/vox_estudio_songs.json`) devuelve 13 cantos; «Un día iré» tiene 4 voces aunque sus
  títulos varíen de acento (`ire`/`iré`); «Quiero cantar» tiene 7 en el orden Soprano 1, Soprano 2,
  Contralto, Tenor 1, Tenor 2, Bajo, Melodía 2. Caso extra: dos pistas de cantos distintos («Soprano vox
  estudio - Canto A», «Tenor vox estudio - Canto B») en el MISMO `id_collection` dan 2 cantos, y la
  misma pista de «Canto A» en otro álbum se une al primero.
- AC3 Cambiar de voz mantiene la posición (±1 s) y el estado play/pause (test de `ChoralPracticeModel`
  con `SongModel` y un `AudioEngine` falso, como en `test/model/song_model_queue_test.dart`).
- AC4 Con A=10 s, B=20 s, repeat=2, pauseBetween=0: al recibir position 20 s el modelo hace seek(10) una
  vez; a la segunda vez que llega a 20 s pausa y `isLooping` pasa a false.
- AC5 `setPitch` lanza `UnsupportedError` → `pitchAvailable == false`, sin excepción al usuario.
- AC6 `SmartLists.build` incluye 'choral-practice' solo si hay pistas vox estudio.
- AC7 `applySongFilters` con `choral: true` deja solo pistas vox estudio (sin chip en la UI, ver B.6).
  Además `Catalog.songs` excluye las corales: no salen en búsqueda, temas, artistas, álbumes, Aleatorio,
  Nuevas, «Nunca escuchadas» ni radio; los álbumes solo corales no se listan (`test/model/catalog_choral_test.dart`).
- AC8 Caché de catálogo antigua (sin `id_collection`) carga sin error.
- AC9 Widget test: `ChoralPracticePage` muestra los chips de voz y al tocar «Contralto» llama al cambio
  de voz (smoke test, sin audio real).
- AC10 `fvm flutter analyze` sin errores nuevos; `fvm flutter test` en verde para los tests tocados
  (`test/model/*choral*`, `smart_lists_test`, `song_filters_test`, `catalog_parsing_test`,
  `song_model_*`).

## Convenciones del repo

- `fvm flutter` siempre (3.50.x). Sin CLAUDE.md en el repo; mirar `docs/modernization/` para estilo.
- Textos en español, tono sobrio (ver `speed_sheet.dart`, `song_actions_sheet.dart`).
- Colores: `AppPalette` (`lib/utils/palette.dart`). Fuente Lato ya configurada.
- Commits sin trailers de Claude; mensajes `feat(...)`/`test(...)` en español como el historial.
- Nada de `git stash`. Evidencia en `docs/feat/practica-coral/evidence/`.
