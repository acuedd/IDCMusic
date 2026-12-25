# idcmusic — código de Acaplayer

Proyecto Flutter de **Acaplayer**, el reproductor Android de cantos a capela de la Iglesia de Cristo. Este archivo es la guía para quien va a tocar el código. La presentación del producto, los principios y el flujo de trabajo están en el [README de la raíz](../README.md); los cambios por versión, en [CHANGELOG.md](CHANGELOG.md).

- Paquete Android: `gt.com.acuedd.idcmusic` (el nombre interno `church_of_christ` en `pubspec.yaml` se conserva por compatibilidad).
- Versión: `version:` en `pubspec.yaml`, formato `X.Y.Z+build`.
- Dart SDK `>=3.6.0 <4.0.0`, Flutter `stable` vía fvm, `minSdk` 24, `targetSdk` 36, `compileSdk` 37.

## Comandos

```sh
fvm flutter pub get
fvm flutter run                                   # dispositivo o emulador Android
fvm flutter run --dart-define=API_BASE=http://10.0.2.2:8787   # contra el mock local
fvm flutter test test/model                       # tests de un dominio
fvm flutter test                                  # suite completa
fvm flutter analyze --no-pub
fvm flutter build apk --release
fvm flutter build appbundle --release             # requiere cmdline-tools
```

Herramientas de generación, solo cuando cambian los assets de origen:

```sh
fvm dart run flutter_launcher_icons              # icono adaptativo desde assets/icons/launcher/
fvm dart run flutter_native_splash:create        # splash nativo desde assets/icons/splash/
fvm dart run tool/pad_splash.dart                # rellena los PNG del splash para Android 12
```

## Cómo está organizado

```
lib/
├── main.dart                 Arranque: providers, audio_service, tema, rutas
├── config/
│   ├── net/                  Cliente HTTP, API_BASE por --dart-define, parseo del backend
│   ├── routes.dart           Rutas con nombre
│   ├── storage_manager.dart  SharedPreferences y rutas de archivos locales
│   └── rehearsal_providers.dart
├── model/                    Estado de dominio (ChangeNotifier) y lógica pura
│   ├── catalog*.dart         Catálogo, índices por álbum/artista/tema, caché en disco
│   ├── name_cleaner.dart     Saneado de nombres al indexar
│   ├── search_*.dart         Índice y modelo de búsqueda
│   ├── favorite/download/playlists/history/song_notes/lyrics_cache
│   ├── smart_lists.dart · song_filters.dart · listening_stats.dart · radio.dart
│   ├── choral_*.dart         Práctica coral y mezcla de voces
│   ├── rehearsal_*.dart · repertoires_model.dart · sheet_music_model.dart
│   ├── daily_message_model.dart · widget_settings_model.dart
│   └── theme_model.dart · support_model.dart · app_mode_model.dart
├── player/
│   ├── audio/                AudioEngine (just_audio), handler de audio_service,
│   │                         crossfade, ecualizador, orden aleatorio
│   ├── car/                  Biblioteca para Android Auto
│   └── rehearsal/            Motor de varias pistas sincronizadas
├── provider/                 ViewState base para modelos de pantalla
├── service/                  Integraciones con el sistema
│   ├── deep_link_service     acaplayer.info/s/<id> → canción, lista o repertorio
│   ├── daily_notification_service · playback_controls_service
│   ├── backup_service        Respaldo y restauración en un archivo
│   ├── widget_bridge · widget_cover_store   Canal nativo del widget de inicio
│   ├── story_*               Compartir como estado (imagen y vídeo)
│   └── coffee_store          Google Play Billing
├── ui/
│   ├── page/                 Pantallas (tab/, library/, playlists/, rehearsal/, player…)
│   ├── widgets/              Componentes reutilizables
│   └── helper/
└── utils/                    Colores y paleta, háptica, escalado de texto, off_main
```

Carpetas hermanas:

| Ruta | Contenido |
|---|---|
| `android/` | Proyecto Android: widget de inicio (AppWidgetProvider), canales nativos, Android Auto, `keep.xml` para que `shrinkResources` no borre los iconos de la notificación. |
| `ios/` | Proyecto iOS. Compila, pero no se prueba ni se publica. |
| `assets/` | Fuentes (Lato, Nunito), iconos de launcher y splash, imágenes. `CHANGELOG.md` se empaqueta como asset para «Novedades». |
| `test/` | Tests por dominio: `model/`, `player/`, `service/`, `widgets/`, `network/`, `utils/`, con `fixtures/`. |
| `tool/` | Scripts de desarrollo (`pad_splash.dart`). |
| `tools/deeplink-web/` | `assetlinks.json` y la página `/s/` que se publican en acaplayer.info. |

## Convenciones

- **Estado**: un `ChangeNotifier` por dominio en `lib/model/`, inyectado con `provider`. Las pantallas observan lo mínimo necesario: `Selector` o `context.select` antes que `Consumer` del modelo entero.
- **Trabajo pesado fuera del hilo principal**: decodificar JSON, indexar el catálogo y generar imágenes se hace en un isolate aparte con `Isolate.run` (ver `utils/off_main.dart`). El catálogo se indexa una sola vez al cargar.
- **Audio**: todo pasa por `AudioEngine`; la UI no habla con `just_audio` directamente. La notificación, la pantalla de bloqueo y Android Auto salen del mismo `AudioHandler`.
- **Persistencia**: preferencias en `SharedPreferences`; colecciones (listas, historial, notas, progreso) en JSON dentro de los documentos de la app. Todo lo que es del usuario entra en el respaldo.
- **Backend**: el contrato de `webservice.php` es externo. El parseo tolera campos ausentes o con formato cambiado y los tests de `test/network/` cubren los casos raros.
- **Idioma**: textos de interfaz, comentarios, commits y documentación en español.

## Probar

```sh
fvm flutter test test/model test/player        # acotado al dominio tocado
fvm flutter analyze --no-pub
```

La verificación de un cambio se limita a su dominio; la suite completa se corre cuando el cambio cruza dominios o antes de un release. Para probar con red controlada, el [mock del backend](../tools/mock-backend/README.md) sirve el contrato completo, pistas con un tic por segundo para comprobar la sincronía y fallos forzados.

## Release

1. Mover «Sin publicar» del `CHANGELOG.md` a la versión nueva con fecha.
2. Subir `version:` en `pubspec.yaml`.
3. PR de `develop` a `main`, tag `vX.Y.Z`, y construir el `appbundle` desde el tag.

La firma usa el keystore configurado en `android/key.properties`, que no se versiona.
