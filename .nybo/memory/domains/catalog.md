# Domain: catalog

## Purpose
Carga del catálogo completo, caché en disco y todo lo derivado en cliente (novedades, artistas, temas, búsqueda).

## Conventions

- [CATALOG-01] Todo lo que ve la UI se deriva de Catalog en memoria; no se piden listados extra al backend.
<!-- added: 2026-12-24 | feature: nybo-init | confidence: high | verified: 2026-12-24 -->
- [CATALOG-02] Comparar nombres de colección, autor o tema siempre con Catalog.normalize.
<!-- added: 2026-12-24 | feature: nybo-init | confidence: high | verified: 2026-12-24 -->

## Patterns
- Pintar desde catalog_cache.json y refrescar por detrás; sin red se marca offline, no error

## Key Files
- idcmusic/lib/model/catalog.dart
- idcmusic/lib/model/home_model.dart
- idcmusic/lib/model/catalog_cache.dart
- idcmusic/lib/model/search_index.dart
- idcmusic/lib/utils/functions.dart

## Gotchas
- Las pistas Vox Estudio se filtran del catálogo normal y solo se alcanzan por Práctica coral

## Entry Points
- idcmusic/lib/model/home_model.dart
