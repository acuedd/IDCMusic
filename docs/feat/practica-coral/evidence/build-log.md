# Build log — Práctica coral

## A. Modelo y clasificación
- Rojo: `fvm flutter test test/model/choral_practice_test.dart` → falla al cargar (no existe `choral_practice.dart` ni `Song.idCollection`).
- Verde: mismo comando → `+26: All tests passed!` (AC1: 14 títulos + 3 negativos; AC2: fixture 62+3 pistas, 13 cantos, «Un día iré» 4 voces, «Quiero cantar» 7 voces en orden; AC8: caché sin `id_collection`).
- Regresión: `fvm flutter test test/model/catalog_parsing_test.dart test/model/catalog_cache_test.dart` → `+15: All tests passed!`.
- Fixture: `idcmusic/test/fixtures/vox_estudio_songs.json` con forma del API crudo (`{"resources": [...]}`), leído con `convertResponseToListSong`.

## B. Lista inteligente y filtro (modelo)
- Rojo: `fvm flutter test test/model/smart_lists_test.dart test/model/song_filters_test.dart` → falla al cargar (`SongFilters.choral` no existe) y AC6 sin lista.
- Verde: mismo comando → `+20: All tests passed!` (AC6 incluida/ausente, AC7 filtro coral).
