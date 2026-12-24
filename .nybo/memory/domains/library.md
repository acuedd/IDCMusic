# Domain: library

## Purpose
Estado local del usuario: favoritas, descargas, listas, historial, notas, archivos locales, letras guardadas y respaldo.

## Conventions

- [LIBRARY-01] Persistir como JSON en SharedPreferences vía StorageManager.readList/writeList, nunca con otra librería de almacenamiento.
<!-- added: 2026-12-24 | feature: nybo-init | confidence: high | verified: 2026-12-24 -->
- [LIBRARY-02] Cada modelo expone load() idempotente y notifica una sola vez al terminar.
<!-- added: 2026-12-24 | feature: nybo-init | confidence: high | verified: 2026-12-24 -->

## Patterns
- Los archivos descargados se llaman <songid> en el directorio de documentos

## Key Files
- idcmusic/lib/config/storage_manager.dart
- idcmusic/lib/model/download_model.dart
- idcmusic/lib/model/playlists_model.dart
- idcmusic/lib/model/history_model.dart
- idcmusic/lib/model/lyrics_cache.dart

## Gotchas
- readList migra el formato antiguo de localstorage la primera vez que falta una clave

## Entry Points
- idcmusic/lib/config/storage_manager.dart
