<p align="center">
  <img src="assets/icons/launcher/icon_1024.png" alt="Acaplayer" width="96">
</p>

<h1 align="center">Acaplayer · guía del código</h1>

<p align="center">
  <strong>La app Flutter que hay detrás de Acaplayer</strong> (paquete <code>idcmusic</code>).<br>
  Cómo se construye, cómo está organizada y qué reglas sigue.
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-stable%20·%20fvm-02569B?logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-%3E%3D3.6-0175C2?logo=dart&logoColor=white">
  <img alt="Android" src="https://img.shields.io/badge/Android-API%2024%E2%80%9336-3DDC84?logo=android&logoColor=white">
  <img alt="Tests" src="https://img.shields.io/badge/tests-126%20archivos-414141">
</p>

<p align="center">
  <a href="#comandos">Comandos</a> ·
  <a href="#arquitectura">Arquitectura</a> ·
  <a href="#cómo-está-organizado">Organización</a> ·
  <a href="#convenciones">Convenciones</a> ·
  <a href="#release">Release</a>
</p>

---

> La presentación del producto, los principios y el flujo de trabajo están en el [README de la raíz](../README.md).
> Los cambios por versión, en [CHANGELOG.md](CHANGELOG.md), que la app muestra como «Novedades».

## Datos rápidos

| | |
|---|---|
| **Paquete Android** | `gt.com.acuedd.idcmusic` |
| **Nombre interno** | `church_of_christ` en `pubspec.yaml`, por compatibilidad. Todos los imports son `package:church_of_christ/...` |
| **Versión** | `version:` en `pubspec.yaml`, formato `X.Y.Z+build` |
| **Dart / Flutter** | Dart `>=3.6.0 <4.0.0` · Flutter `stable` fijado en `.fvmrc` |
| **Android** | `minSdk` 24 · `targetSdk` 36 · `compileSdk` 37 |
| **iOS** | Compila y se prueba en iPhone/iPad con cuenta gratuita. No se publica en App Store |
| **Superficies** | Teléfonos y tablets, Android Auto, widget de pantalla de inicio, notificación y pantalla de bloqueo |

> **Siempre `fvm flutter`**, nunca `flutter` directo. Así todos compilan con la versión que fija `.fvmrc`.

## Comandos

### Preparar el entorno

```sh
fvm install                 # instala la versión de Flutter que fija .fvmrc
fvm flutter doctor          # Android SDK, cmdline-tools, Xcode (opcional)
fvm flutter pub get
```

Para firmar builds de release copia `android/key.properties.example` a `android/key.properties` y rellena rutas y contraseñas del keystore. Está ignorado por git; sin él, `--release` falla al firmar.

### Ejecutar

```sh
fvm flutter devices                                              # dispositivos disponibles
fvm flutter run                                                  # Android conectado (adb)
fvm flutter run --dart-define=API_BASE=http://10.0.2.2:8787      # emulador Android → mock local
fvm flutter run --dart-define=API_BASE=http://127.0.0.1:8787     # simulador iOS → mock local
fvm flutter run --dart-define=IOS_DOWNLOADS=true                 # iOS con descargas (builds propias)
```

El mock se arranca aparte con `python3 ../tools/mock-backend/server.py 8787`. Ver [su README](../tools/mock-backend/README.md).

### Variables de compilación

No hay `.env` ni flavors. Todo lo configurable por entorno pasa por dos `--dart-define`:

| Variable | Se lee en | Efecto |
|---|---|---|
| `API_BASE` | `lib/utils/url.dart` | Base del backend en lugar de `https://acaplayer.info`. Vacío = producción. |
| `IOS_DOWNLOADS` | `lib/utils/downloads_flag.dart` | `true` activa las descargas en iOS. Por defecto apagadas en iOS (regla 5.2.3 de Apple), siempre activas en Android. |

### Probar y analizar

```sh
fvm flutter test                                   # suite completa (126 archivos)
fvm flutter test test/model                        # un dominio
fvm flutter test test/model/catalog_test.dart      # un archivo
fvm flutter test --name "aleatorio"                # por nombre de test
fvm flutter test --reporter expanded test/player   # salida detallada
fvm flutter analyze --no-pub
fvm dart format lib test
```

- La verificación de un cambio se **acota al dominio tocado**: los tests de esa carpeta más `analyze`.
- La suite completa corre cuando el cambio cruza dominios o antes de un release.
- Lint: `analysis_options.yaml` usa `flutter_lints` con algunas reglas relajadas. `deprecated_member_use` se ignora hasta migrar a `material_ui`.

### Construir

```sh
fvm flutter build apk --release             # APK para instalar con adb
fvm flutter build appbundle --release       # AAB para Google Play (requiere cmdline-tools)
fvm flutter build ios --no-codesign         # comprobar que iOS compila
fvm flutter clean && fvm flutter pub get    # cuando Gradle o el caché de Dart se atascan
```

| Salida | Ruta |
|---|---|
| APK | `build/app/outputs/flutter-apk/app-release.apk` |
| AAB | `build/app/outputs/bundle/release/app-release.aab` |
| Mapa de R8 | `build/app/outputs/mapping/release/mapping.txt` |

### Generar assets

Solo cuando cambian los archivos de origen. La configuración de los generadores vive al final de `pubspec.yaml`.

```sh
fvm dart run flutter_launcher_icons          # icono adaptativo ← assets/icons/launcher/
fvm dart run flutter_native_splash:create    # splash nativo ← assets/icons/splash/
fvm dart run tool/pad_splash.dart            # splash_android12.png con margen para el círculo de Android 12
```

### Depurar en Android

```sh
adb logcat -s flutter                                                  # solo la salida de Dart
adb shell dumpsys package gt.com.acuedd.idcmusic | grep versionName     # versión instalada
adb shell dumpsys gfxinfo gt.com.acuedd.idcmusic                       # rendimiento de frames

# Enlaces compartidos (app links)
adb shell am start -a android.intent.action.VIEW -d "https://acaplayer.info/s/123"
adb shell pm get-app-links gt.com.acuedd.idcmusic
```

Desde el emulador, el host es `10.0.2.2`.

## Arquitectura

Flutter con `provider` para el estado, `just_audio` + `audio_service` para el audio y la sesión multimedia, y persistencia local en `SharedPreferences` y archivos JSON en los documentos de la app.

**Sin cuenta, sin base de datos remota, sin Firebase.** El backend es un `webservice.php` externo del que la app solo lee.

### Capas

```mermaid
flowchart TB
  subgraph UI["ui/ · pantallas y widgets"]
    Pages[page/ · tab/, library/, rehearsal/, settings/]
    Widgets[widgets/ · reproductor, hojas, tarjetas]
  end

  subgraph Model["model/ · estado de dominio (ChangeNotifier)"]
    SongModel[SongModel · cola y reproducción]
    Catalog[Catalog + CatalogCache]
    Library[Favoritas · Descargas · Listas · Historial · Notas]
    Rehearsal[Práctica coral · Planes · Repertorios · Partituras]
    Daily[Mensaje del día · Devocional · Widget]
  end

  subgraph Player["player/ · motor de audio"]
    Engine[AudioEngine ⇐ JustAudioEngine]
    Handler[AcaplayerAudioHandler · audio_service]
    Car[car/ · árbol de Android Auto]
    RehEngine[RehearsalEngine · voces sincronizadas]
  end

  subgraph Service["service/ · integraciones"]
    Net[config/net · AppHttp + Connection]
    Deep[DeepLinkService]
    Backup[BackupService]
    Widget[WidgetBridge · WidgetCoverStore]
    Story[Story* · compartir como estado]
    Notif[DailyNotificationService]
  end

  Storage[(SharedPreferences · JSON en documentos)]
  Backend[(acaplayer.info/webservice.php)]
  OS[Notificación · Bloqueo · Auto · Widget · Intents]

  UI --> Model
  SongModel --> Engine
  Engine <--> Handler
  Handler --> Car
  Handler --> OS
  Rehearsal --> RehEngine
  Model --> Net --> Backend
  Model <--> Storage
  UI --> Service
  Deep --> SongModel
  Widget --> OS
  Story --> OS
  OS -->|app links, botones| Deep
```

| Capa | Regla |
|---|---|
| `ui/` | Solo habla con `model/` y `service/`. Nunca importa `just_audio`, `dio` ni `shared_preferences`. |
| `model/` | No conoce widgets. `ChangeNotifier` con lógica pura y, donde conviene, clases inmutables sin Flutter (`Catalog`, `SearchIndex`, `SmartLists`, `SongFilters`) que se prueban sin `WidgetTester`. |
| `player/` | La única capa que toca `just_audio` y `audio_service`. `AudioEngine` es una interfaz; `JustAudioEngine` la implementa y los tests usan `FakeEngine`. |
| `service/` | Envuelve el sistema: canales nativos, intents, archivos, notificaciones, Play Billing. Interfaces inyectables, así los tests usan dobles (`FakeWidgetBridge`, `FakeCoffeeStore`…) y iOS recibe `NoopWidgetBridge`. |

### Arranque

Lo que hace `main.dart`, en orden:

1. **`StorageManager.init()`** abre `SharedPreferences` y resuelve las rutas de documentos.
2. **`AcaplayerAudioHandler.init()`** levanta el servicio de `audio_service` **sin esperar**: el `Future` se pasa a `MyApp` y `SongModel` lo espera solo antes de abrir la primera cola. Así el arranque no se retrasa.
3. **`AudioSession`** en modo música: pausa al desconectar auriculares, cede el foco en llamadas.
4. **`SystemUiMode.edgeToEdge`** en todas las versiones de Android, para que se vea igual que en Android 15+.
5. **`MyApp`** monta el `MultiProvider` con un modelo por dominio y arranca en `SplashPage`. `HomeModel` pinta el catálogo cacheado al instante y, en paralelo, pide el fresco.
6. **«Seguir escuchando»**: tras cargar las descargas se restaura la última cola en pausa.

### Flujo del catálogo

```mermaid
sequenceDiagram
  participant S as HomeModel
  participant C as CatalogCache
  participant N as Connection (AppHttp)
  participant I as Isolate (offMain)
  participant K as Catalog
  participant U as UI

  S->>C: read()  (catalog_cache.json)
  C-->>S: respuestas crudas o null
  S->>I: decodificar + indexar
  I-->>K: Catalog (inmutable, memoizado)
  K-->>U: novedades, artistas, temas
  S->>N: webservice.php (colecciones, autores, canciones, recientes)
  N-->>I: JSON crudo
  I-->>K: Catalog nuevo
  K-->>U: notifyListeners
  S->>C: write()
```

- **Un solo cliente HTTP.** `AppHttp` (Dio) lo comparten la API, las descargas y la portada del widget. Lo vigila `test/network/single_http_client_test.dart`.
- **Parseo tolerante.** Campos ausentes o con tipo cambiado no rompen la app (`song_parsing.dart`, `decode_response_test.dart`). El contrato del servidor es externo: la app se adapta, nunca se asume un cambio en el backend.
- **Catálogo inmutable.** `Catalog` se construye una vez y lo derivado (artistas con conteo, temas, «descubre hoy») se memoiza. `NameCleaner` unifica puntuación, duplicados y variantes de un mismo artista al indexar.
- **Fuera del hilo principal.** Decodificar JSON, indexar y componer imágenes van a otro isolate con `offMain` (`utils/off_main.dart`). Las funciones que se envían solo pueden capturar datos simples.

### Reproducción

```mermaid
flowchart LR
  UI[Botones · gestos · Auto · notificación] --> SM[SongModel]
  SM -->|setSongs / open / seek| AE[AudioEngine]
  AE --> JAE[JustAudioEngine]
  JAE --> JA[(just_audio)]
  JA -->|estado| H[AcaplayerAudioHandler]
  H -->|notificación, bloqueo, Auto| OS
  OS -->|siguiente, anterior, seek| AE
  JAE --> CF[Crossfade]
  JAE --> EQ[Equalizer Android]
  JAE --> SH[QueueShuffleOrder]
```

| Pieza | Qué hace |
|---|---|
| `SongModel` | Estado del reproductor para toda la app: cola, índice, posición, aleatorio, repetición, tramo A–B, velocidad, tono, temporizador, radio al terminar y «saltar la pista que no carga». |
| `AcaplayerAudioHandler` | Lee el estado directo del `AudioPlayer`, pero manda los **mandos** al `AudioEngine`. Así notificación y coche aplican las mismas reglas que los botones (fundido, «anterior» reinicia tras 3 s). |
| `player/car/` | Árbol que Android Auto recorre (`CarLibrary`, `CarFavorites`) sobre el mismo handler. Lo elegido en el coche vuelve a `SongModel` por `onPlaySongs`. |
| `player/rehearsal/` | Motor aparte para el **mezclador de voces**: varias pistas locales sincronizadas con una maestra, volumen y solo por voz. Nunca hace streaming: cada voz debe estar descargada. |

### Persistencia

| Qué | Dónde | Quién |
|---|---|---|
| Preferencias, tema, ajustes, flags | `SharedPreferences` | `StorageManager`, cada modelo |
| Catálogo cacheado | `catalog_cache.json` | `CatalogCache` |
| Listas, historial, notas, estadísticas, planes, progreso, repertorios | JSON en documentos | cada `*Model` con `load()` / `save()` |
| Audio descargado, letras, partituras, portadas del widget | Archivos en documentos | `DownloadModel`, `LyricsCache`, `SheetMusicModel`, `WidgetCoverStore` |
| Respaldo del usuario | Un archivo exportable | `BackupService` reúne todo lo anterior |

> Todo lo que es del usuario entra en el respaldo. Si un modelo nuevo guarda datos personales, hay que añadirlo a `BackupService` y a su test.

### Integraciones con el sistema

Código nativo en `android/app/src/main/kotlin/gt/com/acuedd/idcmusic/`.

| Integración | Dart | Nativo |
|---|---|---|
| Widget de inicio | `service/widget_bridge.dart`, `widget_cover_store.dart`, `model/widget_settings_model.dart` | `AcaplayerWidgetProvider.kt`, `res/xml/widget_acaplayer_info.xml`. Canal `gt.com.acuedd.idcmusic/widget` |
| Compartir como estado (vídeo) | `service/story_video_service.dart`, `story_video_bridge.dart` | `StoryVideoEncoder.kt`, `StoryFrameComposer.kt`, `AudioWaveform.kt` |
| Partituras (PDF / imagen) | `service/file_opener.dart` | `SheetFileProvider.kt`, `res/xml/file_paths.xml` |
| Android Auto | `player/car/`, `AcaplayerAudioHandler` | `res/xml/automotive_app_desc.xml`, manifest |
| Enlaces `acaplayer.info/s/<id>` | `service/deep_link_service.dart` (`app_links`) | intent-filter en el manifest. `assetlinks.json` se publica desde `tools/deeplink-web/` |
| Notificación diaria | `service/daily_notification_service.dart` (`flutter_local_notifications`, `timezone`) | Permiso `POST_NOTIFICATIONS` pedido al arrancar |
| «Invítame un café» | `service/coffee_store.dart`, `model/support_model.dart` | `in_app_purchase` (Play Billing) |

`main.dart` elige la implementación por plataforma una sola vez (`MethodChannelWidgetBridge` en Android, `NoopWidgetBridge` en el resto) y la inyecta. Los tests inyectan dobles.

### Interfaz adaptativa

`utils/adaptive.dart` define `WindowClass` (`compact`, `medium`, `expanded`) por ancho de ventana y `ShellScope`, lo que el shell de pestañas ofrece a sus páginas.

| Ventana | Navegación | Disposición |
|---|---|---|
| Teléfono (`compact`) | Barra inferior | Una columna, mini reproductor propio por página |
| Tablet (`medium`) | Riel lateral | Un solo mini reproductor para toda la app |
| Tablet ancha (`expanded`) | Barra lateral con buscador | Lista y detalle lado a lado (`library_tabs.dart`), panel de letra, cola y notas en el reproductor (`player_wide_layout.dart`) |

Las páginas abiertas con `Navigator.push` sobre el shell no tienen `ShellScope` y llevan su propio mini reproductor.

## Cómo está organizado

```
lib/
├── main.dart                 Arranque: providers, audio_service, tema, rutas
│
├── config/
│   ├── net/                  AppHttp (único cliente Dio) y excepciones de la API
│   ├── routes.dart           Rutas con nombre
│   ├── storage_manager.dart  SharedPreferences y rutas de archivos locales
│   ├── image_cache_config.dart
│   └── rehearsal_providers.dart        Providers del modo ensayo
│
├── model/                    Estado de dominio (ChangeNotifier) y lógica pura
│   ├── song_model.dart       SongModel (reproductor), Song, Tag
│   ├── catalog*.dart         Catálogo inmutable, índices, caché en disco
│   ├── name_cleaner · song_parsing     Saneado y parseo tolerante
│   ├── search_index · search_model
│   ├── favorite · download · playlists · history · song_notes · lyrics_cache · local_songs
│   ├── smart_lists · song_filters · listening_stats · radio · equalizer_model
│   ├── choral_practice* · choral_mix · practice_clock
│   ├── rehearsal_plans · rehearsal_progress · repertoires · sheet_music
│   ├── daily_message · widget_settings · story_options
│   └── theme · support · app_mode · changelog · home
│
├── player/
│   ├── audio/                AudioEngine (interfaz), JustAudioEngine, AcaplayerAudioHandler,
│   │                         crossfade, equalizer, queue_shuffle_order
│   ├── car/                  CarLibrary, CarFavorites, AppCarSource (Android Auto)
│   └── rehearsal/            RehearsalEngine y su implementación con just_audio
│
├── provider/                 ViewState* base para listas con carga, error y refresco
│
├── service/                  Integraciones con el sistema
│   ├── deep_link_service     acaplayer.info/s/<id> → canción, lista o repertorio
│   ├── daily_notification_service · playback_controls_service
│   ├── backup_service        Respaldo y restauración en un archivo
│   ├── widget_bridge · widget_cover_store      Canal nativo del widget de inicio
│   ├── story_*               Compartir como estado (imagen, vídeo, vista previa)
│   ├── file_opener           Abrir partituras con la app del sistema
│   ├── changelog_source      Lee CHANGELOG.md para «Novedades»
│   └── coffee_store          Google Play Billing
│
├── ui/
│   ├── page/                 Pantallas sueltas: reproductor, álbum, artista, búsqueda, splash…
│   │   ├── tab/              Pestañas del shell: inicio, favoritas, descargas, listas, ajustes
│   │   ├── library/          Biblioteca con lista + detalle en tablets
│   │   ├── playlists/ · rehearsal/ · settings/
│   ├── widgets/              Componentes reutilizables: player_*, *_sheet, story_*, carruseles
│   └── helper/               Tema y refresco
│
└── utils/                    adaptive, colores y paleta, háptica, text_scale, off_main,
                              url (API_BASE), downloads_flag, mensajes y devocionales (datos)
```

### Carpetas hermanas

| Ruta | Contenido |
|---|---|
| `android/` | Proyecto Android (Kotlin + Gradle KTS): widget de inicio, codificador de vídeo para estados, `FileProvider` de partituras, declaración de Android Auto. |
| `ios/` | Proyecto iOS para iPhone y iPad (`TARGETED_DEVICE_FAMILY = 1,2`). Sin widget ni Auto. Descargas solo con `IOS_DOWNLOADS=true`. |
| `assets/` | Fuentes (Lato, Nunito con su licencia OFL), iconos de launcher y splash, imágenes. `CHANGELOG.md` se empaqueta como asset. |
| `test/` | `model/` (46) · `widgets/` (48) · `player/` (12) · `service/` (9) · `utils/` (8) · `network/` (3) · `fixtures/` con JSON real del backend. |
| `tool/` | Scripts de desarrollo (`pad_splash.dart`). |
| `tools/deeplink-web/` | `assetlinks.json` y la página `/s/` que se publican en acaplayer.info. Ver [su README](tools/deeplink-web/README.md). |

> **`android/app/src/main/res/raw/keep.xml`** evita que `shrinkResources` borre los iconos que `audio_service` carga por nombre. Sin él, la notificación sale sin controles en el build de Play.

## Convenciones

| Tema | Regla |
|---|---|
| **Estado** | Un `ChangeNotifier` por dominio en `lib/model/`, inyectado en `main.dart` con `provider`. Las pantallas observan lo mínimo: `Selector` o `context.select` antes que `Consumer` del modelo entero. |
| **Hilo principal** | Decodificar JSON, indexar y generar imágenes se hace con `offMain`. El catálogo se indexa una sola vez al cargar. |
| **Audio** | Todo pasa por `AudioEngine`; la UI no habla con `just_audio`. Notificación, pantalla de bloqueo y Android Auto salen del mismo `AudioHandler`. |
| **Persistencia** | Preferencias en `SharedPreferences`; colecciones en JSON en los documentos de la app. Todo lo del usuario entra en `BackupService`. |
| **Backend** | El contrato de `webservice.php` es externo. El parseo tolera campos ausentes o cambiados; `test/network/` cubre los casos raros. |
| **Plataforma** | Lo que solo existe en Android (widget, Auto, Billing, vídeo nativo) se abstrae con una interfaz que `main.dart` resuelve una vez. En la UI, `Platform.isAndroid` solo oculta la opción que no aplica, no cambia la lógica. |
| **Rendimiento** | La app se usa en teléfonos de gama baja. Nada pesado en `build`, listas perezosas y animaciones que respeten el ajuste «Animaciones» de `ThemeModel`. |
| **Tests** | Un archivo por comportamiento, no por clase (`song_model_queue_test.dart`, `song_model_pitch_test.dart`…). Los modelos se prueban sin widgets; los servicios, con dobles del canal nativo. |
| **Idioma** | Textos de interfaz, comentarios, commits y documentación en español. |
| **Changelog** | Cada cambio visible se anota en «Sin publicar» de `CHANGELOG.md` en el mismo PR, en secciones Inicio / Reproductor / Catálogo / Biblioteca / Corregido. El formato lo vigila `test/service/changelog_source_test.dart`. |

## Release

1. Mover «Sin publicar» del `CHANGELOG.md` a `## [X.Y.Z] - D de mes de AAAA` con una línea de resumen.
2. Subir `version:` en `pubspec.yaml` (`X.Y.Z+build`, build = anterior + 1).
3. PR de `develop` a `main` con título `release: X.Y.Z`. Tras mergear, tag `vX.Y.Z` en `main`.
4. Construir **desde el tag**, en un checkout limpio:

   ```sh
   fvm flutter build appbundle --release
   fvm flutter build apk --release
   ```

5. Guardar el `.aab`, el `.apk`, `mapping.txt` y los símbolos nativos (van dentro del `.aab`, en `BUNDLE-METADATA/`) junto con las notas de Play (máximo 500 caracteres, español neutro).

> La firma usa el keystore de `android/key.properties`, que no se versiona.
> `targetSdk` se mantiene en 36 por exigencia de Play; `compileSdk` puede ir por delante.
