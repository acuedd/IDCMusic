# Domain: player

## Purpose
Motor de audio, cola, sesión multimedia, Android Auto y estado de reproducción compartido.

## Conventions

- [PLAYER-01] SongModel habla con el audio solo a través de la abstracción AudioEngine; just_audio no se importa fuera de lib/player/.
<!-- added: 2026-12-24 | feature: nybo-init | confidence: high | verified: 2026-12-24 -->
- [PLAYER-02] Los widgets que siguen la posición usan StreamBuilder sobre snapshots, nunca notifyListeners por tick.
<!-- added: 2026-12-24 | feature: nybo-init | confidence: high | verified: 2026-12-24 -->
- [PLAYER-03] Los mandos del sistema (notificación, Auto) pasan por AcaplayerAudioHandler hacia AudioEngine, con las mismas reglas que los botones de la app.
<!-- added: 2026-12-24 | feature: nybo-init | confidence: high | verified: 2026-12-24 -->

## Patterns
- Generación (_generation) en SongModel para ignorar errores de aperturas anteriores
- Fallo de pista: marcar su id en _failedIds, avisar por notices y saltar a la siguiente reproducible

## Key Files
- idcmusic/lib/model/song_model.dart
- idcmusic/lib/player/audio/audio_engine.dart
- idcmusic/lib/player/audio/just_audio_engine.dart
- idcmusic/lib/player/audio/acaplayer_audio_handler.dart
- idcmusic/lib/player/car/car_library.dart

## Gotchas
- isShrinkResources borra los iconos de audio_service: keep.xml es obligatorio
- Una sesión restaurada deja el motor vacío hasta el primer play (_restoredPending)

## Entry Points
- idcmusic/lib/main.dart
