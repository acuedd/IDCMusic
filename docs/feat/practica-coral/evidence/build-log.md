# Build log — Práctica coral

## A. Modelo y clasificación
- Rojo: `fvm flutter test test/model/choral_practice_test.dart` → falla al cargar (no existe `choral_practice.dart` ni `Song.idCollection`).
- Verde: mismo comando → `+26: All tests passed!` (AC1: 14 títulos + 3 negativos; AC2: fixture 62+3 pistas, 13 cantos, «Un día iré» 4 voces, «Quiero cantar» 7 voces en orden; AC8: caché sin `id_collection`).
- Regresión: `fvm flutter test test/model/catalog_parsing_test.dart test/model/catalog_cache_test.dart` → `+15: All tests passed!`.
- Fixture: `idcmusic/test/fixtures/vox_estudio_songs.json` con forma del API crudo (`{"resources": [...]}`), leído con `convertResponseToListSong`.

## B. Lista inteligente y filtro (modelo)
- Rojo: `fvm flutter test test/model/smart_lists_test.dart test/model/song_filters_test.dart` → falla al cargar (`SongFilters.choral` no existe) y AC6 sin lista.
- Verde: mismo comando → `+20: All tests passed!` (AC6 incluida/ausente, AC7 filtro coral).

## Cambio de spec: clave de unificación por nombre del canto
- Pedido del usuario (vía coordinador): `id_collection` puede tener varios cantos → la clave de `ChoralSong` pasa a ser `normalize(songTitle)` (`search_index.dart`). `id_collection` queda en `Song` pero ya no agrupa.
- Título: `name_collection` mayoritario sin « - Vox estudio» si normaliza igual que la clave; si no, el `songTitle` más frecuente.
- Tests ajustados: `test/model/choral_practice_test.dart` (clave `un dia ire`; caso extra AC2: dos cantos en el mismo `id_collection` → 2 grupos, mismo canto en otro álbum se une; lista exacta de los 13 títulos).
- `fvm flutter test test/model/choral_practice_test.dart` → `+27: All tests passed!`.

## C. Modelo del modo práctica
- Rojo: `fvm flutter test test/model/choral_practice_model_test.dart` → no compila (no existe `choral_practice_model.dart` ni `AudioEngine.setPitch`).
- Verde: mismo comando → `+10: All tests passed!` (AC3 cambio de voz con posición y play/pausa, preferencias de voz; AC4 bucle A=10/B=20/repeat=2 sin pausa: un seek(10) y luego pausa con `isLooping=false`; pausa de 2 s entre vueltas; secciones persistidas; AC5 `UnsupportedError` → `pitchAvailable=false`; tono −6…+6 y restauración de tono/velocidad al salir; cuenta 1-2-3-4 escalada por la velocidad).
- Regresión: `fvm flutter test test/model/song_model_*.dart test/player` → `+69: All tests passed!`.

## B/C/D. Interfaz
- `ChoralPracticePage` (voces, progreso con marcadores A/B, transporte −10/A/Play/B/+10, bucle con repeticiones y pausa 2 s, secciones, velocidad 0.5–1.5, tono −6…+6 o «No disponible en este dispositivo», cuenta 1-2-3-4 con número grande, letra con `LyricsCard`, «Mis notas»).
- `ChoralSongsPage` (una fila por canto con «N voces» y chips; menú «Ver pistas sueltas»), insignia «PRÁCTICA CORAL» y «Voz · Canto» en `SongItem`, chip «Práctica coral» en `SongListControls` (solo si la lista trae pistas vox), «Practicar (modo coral)» y «Cambiar de voz…» en `SongActionsSheet`, botón «Practicar» en la barra superior del reproductor, ajuste «Agrupar pistas Vox Estudio por canto» en Ajustes › Reproducción.
- Rojo AC9: `fvm flutter test test/widgets/choral_practice_page_test.dart` → «setState() or markNeedsBuild() called during build» (start() en initState). Arreglo: start() tras el primer frame y restauración de tono/velocidad en microtarea.
- Verde: `fvm flutter test test/widgets/choral_practice_page_test.dart test/model/choral_practice_model_test.dart` → `+11: All tests passed!`.
- Regresión: `player_page_test`, `playlists_smoke_test`, `settings_smoke_test`, `history_smoke_test`, `smart_lists_test`, `song_filters_test`, `choral_practice_test` → `+59: All tests passed!`.
- `fvm flutter analyze lib test`: 0 errores; 136 avisos/infos, todos previos salvo el info `depend_on_referenced_packages` de `fake_async` en el test nuevo (el mismo que ya tiene `song_model_queue_test.dart`).

## D. Versión y cierre
- `pubspec.yaml` → `3.9.0+52`; entrada `[3.9.0]` en `CHANGELOG.md` (Novedades se lee de ahí). La guía de novedades (`kFeatureTourVersion`) no se tocó: 3.8.1 tampoco la cambió.
- `fvm flutter test test/service/changelog_source_test.dart test/utils/app_version_test.dart test/widgets/feature_tour_test.dart` → `+12: All tests passed!`.
- `fvm flutter analyze` (proyecto): 0 errores, 138 avisos/infos (heredados, más el info de `fake_async` en el test nuevo).
- Tests de AC10 (choral_*, smart_lists, song_filters, catalog_parsing, song_model_*, choral_practice_page): `+119: All tests passed!`.
- Suite completa (cupo en presupuesto, ~10 s): `fvm flutter test` → `+347: All tests passed!`.
- `fvm flutter build apk --debug` → `✓ Built build/app/outputs/flutter-apk/app-debug.apk` (26 s). No se instaló en ningún dispositivo.

## Ronda 2 — corales fuera de la navegación normal (pedido del usuario)
- Rojo: `fvm flutter test test/model/catalog_choral_test.dart test/model/choral_practice_test.dart` → no compila (`choralSongs`, `allSongs`, `DeepLinks.choralFor`, `Song.choralHint` no existen).
- Verde: `catalog_choral_test` (songs/choralSongs/allSongs; sin corales en búsqueda, temas, artista, álbum mixto; álbum solo coral fuera de `collections`; radio sin corales; enlace coral → modo práctica; lista compartida con coral se respeta) y `choral_practice_test` (+3: `choral` en toJson, hint true sin marca cuenta, hint false no reparsea, caché vieja parsea) en verde.
- Rojo `smart_lists_test` AC6 al particionar (usaba `catalog.songs`) → arreglado con `catalog.choralSongs`.
- Aislamiento de cola: `choral_practice_model_test` (+3): snapshot `completed` con radio activa y cola de una pista → la radio ni se consulta, sin `insertAt`/`seekToIndex`/`next`, `next()` no hace nada; `setPitch` no toca la cola; B al final («completada») vuelve a A y suena. Rojo: no compilaba (`SongModel.practiceLock`).
- Progreso sin duración: `choral_practice_page_test` comprueba «--:--» ×2 con un snapshot sin duración.
- `fvm flutter test test/model/choral_practice_model_test.dart test/widgets/choral_practice_page_test.dart` → `+14: All tests passed!`.
- Suite completa `fvm flutter test` → `+357: All tests passed!`. `fvm flutter analyze` → 0 errores (139 avisos/infos, heredados de archivos tocados solo con un import).
- `fvm flutter build apk --release` → `✓ Built build/app/outputs/flutter-apk/app-release.apk (70.4MB)` (27 s). No instalado (lo instala el coordinador). `android/key.properties` está ignorado y no se commiteó.
