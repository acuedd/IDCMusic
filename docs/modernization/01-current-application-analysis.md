# 01 — Análisis del aplicativo actual (IDC Music → FaithTunes)

> Documento de ingeniería inversa funcional y técnica. Todas las rutas son relativas a `IDCMusic/idcmusic/` salvo indicación. Clasificación de cada hallazgo: **[Código]** confirmado mediante código, **[Ejecución]** confirmado mediante ejecución, **[Inferido]**, **[Parcial]** parcialmente implementado, **[No verificable]**, **[Mejora]** propuesta de mejora.

Índice: [1.1 Inventario tecnológico](#11-inventario-tecnológico) · [1.2 Arquitectura](#12-arquitectura-actual) · [1.3 Inventario funcional](#13-inventario-funcional) · [1.4 Flujos](#14-flujos-de-usuario) · [1.5 Motor de audio](#15-motor-de-reproducción-musical) · [1.6 Modelo de datos](#16-modelo-de-datos) · [1.7 Deuda técnica](#17-deuda-técnica)

---

## 1.0 Identidad del proyecto

| Atributo | Valor | Evidencia |
|---|---|---|
| Nombre comercial | "IDC Music" | `lib/main.dart:117` (`title: 'IDC Music'`) |
| Nombre de paquete Dart | `church_of_christ` | `pubspec.yaml:1` |
| Descripción | "application for Acapella music" | `pubspec.yaml:2` |
| Versión | 3.0.0+14 | `pubspec.yaml:4` |
| applicationId Android / bundle iOS | `gt.com.acuedd.idcmusic` | `android/app/build.gradle:41`, `ios/Runner.xcodeproj/project.pbxproj:373` |
| Licencia | MIT (2020) | `IDCMusic/LICENSE:1` |
| Repositorio | 10 commits, 2020-11-03 → 2021-01-07, 2 autores | `git log` en `IDCMusic/` |
| Estado del árbol | HEAD detached en `d1d32f0`; 56 cambios sin commit (migración provider→bloc solo en disco) | `git status --short` |

**[Inferido]** El dominio es música cristiana a capela ("Iglesia de Cristo", "coros"): lo indican el nombre de paquete, la descripción, el enlace de WhatsApp "me interesa apoyar en el app" (`lib/utils/url.dart:16`) y el texto "Iglesia de Cristo GT" en `lib/generals/ui/screens/about.dart:144-161`. El `CHANGELOG.md` local (`idcmusic/CHANGELOG.md`) describe otra aplicación de 2019 (eventos, bautismos, "admissions statistics"): es un archivo heredado de una plantilla anterior del mismo autor, no describe esta app. **[Código]**

---

## 1.1 Inventario tecnológico

### 1.1.1 Lenguajes, frameworks y SDK

| Elemento | Valor | Evidencia | Clasificación |
|---|---|---|---|
| Lenguaje | Dart 2.x **sin null safety** (`List()`, `new`, sin `?`/`!`) | `lib/utils/functions.dart:152`, `lib/bloc/repository/idc_api.dart:23` | [Código] |
| Restricción SDK declarada | `>=2.2.2 <3.0.0` | `pubspec.yaml:7` | [Código] |
| SDK resuelto en lock | Dart `>=2.10.0-110 <2.11.0`, Flutter `>=1.20.0 <2.0.0` | `pubspec.lock:528-530` | [Código] |
| Lock generado | 2021-04-10 | `pubspec.lock:1` | [Código] |
| Canal Flutter | stable, revisión `bbfbf177…` (Flutter 1.22.x, Q4 2020) | `.metadata:7-9` | [Inferido] |
| Patrón de estado | BLoC (`flutter_bloc`) con eventos/estados `Equatable` | `lib/main.dart:77-108` | [Código] |
| Build Android | AGP 3.5.0, Gradle 5.6.2, Kotlin 1.3.50, `jcenter()` | `android/build.gradle:2,9`, `android/gradle/wrapper/gradle-wrapper.properties:6` | [Código] |
| Android SDK | compileSdk 28, minSdk 16, targetSdk 28, multidex | `android/app/build.gradle:29,42,43,46` | [Código] |
| Android embedding | `io.flutter.app.FlutterApplication` (v1) **y** meta-data `flutterEmbedding=2` | `android/app/src/main/AndroidManifest.xml:11,46-48` | [Código] |
| Firma release | Usa la clave **debug** | `android/app/build.gradle:63` | [Código] |
| iOS | Deployment target 8.0, sin `UIBackgroundModes`, sin entitlements | `project.pbxproj:342`, `ios/Runner/Info.plist` | [Código] |
| Plataformas | Android e iOS (carpetas presentes). Sin web/desktop | árbol del proyecto | [Código] |
| Tests | Ninguno (`test/` ausente, 0 `*_test.dart`) | `find` | [Código] |
| CI / linter | Ninguno (`.github/`, `codemagic.yaml`, `analysis_options.yaml` ausentes) | `find` | [Código] |
| i18n | Ninguna; textos hardcodeados en español con mezcla de inglés | `lib/player/ui/screens/tab/principal_screen.dart`, `lib/player/ui/screens/album_page.dart:117` | [Código] |

### 1.1.2 Dependencias

**Hallazgo crítico [Código]:** el `pubspec.yaml` **no declara** cuatro paquetes que el código importa. Con este pubspec el proyecto no compila.

| Paquete importado | Archivos que lo importan | ¿En pubspec.yaml? | ¿En pubspec.lock? |
|---|---|---|---|
| `flutter_bloc` | 18 (p. ej. `lib/main.dart:17`) | No | No |
| `assets_audio_player` | 15 (p. ej. `lib/main.dart:19`, `lib/bloc/bloc/AudioPlayerBloc.dart:1`) | No | No |
| `equatable` | 7 (p. ej. `lib/generals/features/generalRequestEvent.dart:1`) | No | No |
| `intl` | 1 (`lib/main.dart:18`) | No | Solo transitivo (0.16.1) |

Dependencias declaradas (`pubspec.yaml:14-48`) y su uso real:

| Paquete | Declarado | Resuelto (lock) | Importado | Estado de mantenimiento (consulta 2026-12-22) |
|---|---|---|---|---|
| dio | ^3.0.1 | 3.0.10 | Sí (`lib/utils/url.dart:5`) | Versión 3.x obsoleta (actual 5.x) |
| http | ^0.12.2 | 0.12.2 | Sí (`lib/utils/url.dart:4`) | Obsoleta (actual 1.x) |
| shared_preferences | ^0.5.8 | 0.5.12+4 | Sí | Obsoleta (actual 2.x) |
| package_info | ^0.4.1 | 0.4.3+2 | Sí (`about.dart`) | **Discontinuado** (reemplazado por `package_info_plus`) |
| flutter_web_browser | ^0.12.0 | 0.12.0 | Sí | Obsoleta |
| flutter_mailer | ^1.0.1 | 1.0.1 | Sí (`about.dart`) | Bajo mantenimiento |
| cached_network_image | ^2.2.0+1 | 2.3.3 | Sí | Obsoleta (actual 3.x) |
| row_collection | ^0.2.4 | 0.2.4 | Sí | Sin mantenimiento aparente |
| flutter_markdown | ^0.4.4 | 0.4.4 | Sí (`changelog.dart`) | Obsoleta |
| bubble_bottom_bar | ^1.2.0 | 1.2.0 | Sí (`tab_navigator.dart`) | Sin mantenimiento aparente |
| audioplayers | ^0.17.0 | 0.17.0 | **No** | Declarado pero no usado |
| device_info | ^0.4.2+4 | 0.4.2+10 | **No** | Discontinuado (`device_info_plus`) |
| localstorage | ^3.0.3+6 | 3.0.3+6 | **No** | — |
| provider | ^4.3.2+3 | 4.3.2+3 | **No** | Resto de la migración provider→bloc |
| path_provider | ^1.6.24 | 1.6.24 | **No** | — |
| cupertino_icons, typicons_flutter, flutter_vector_icons | varias | — | **No** | — |
| shimmer, pull_to_refresh, toast | varias | — | **No** | — |

Resumen: 11 de 22 paquetes declarados no se usan; 4 paquetes usados no se declaran. **[Código]**

### 1.1.3 Compatibilidad con plataformas modernas

| Requisito actual (consulta 2026-12-22) | Estado del proyecto | Impacto |
|---|---|---|
| Google Play exige targetSdk 36 (apps nuevas y actualizaciones desde 2026-08-31) | targetSdk 28 | No publicable sin migración de toolchain completa |
| AGP 3.5 / Gradle 5.6 / jcenter | Incompatibles con JDK 17+ y Android Studio actual; jcenter apagado | El proyecto Android no compila en un entorno actual |
| Flutter 3.50 / Dart 3.14 (estable) | Dart 2.10 sin null safety | Toda la base debe migrarse a null safety y a APIs nuevas (`accentColor`, `buttonColor` eliminados) |
| iOS: build con Xcode 26+ | Deployment target 8.0, Podfile antiguo | Requiere regenerar el proyecto iOS |
| Embedding Android v2 obligatorio | Mezcla v1/v2 | Plugins actuales rechazan el embedding v1 |

**Conclusión [Inferido]:** el proyecto no es ejecutable ni publicable en su estado actual sin una migración que equivale, en esfuerzo, a reescribir la mayor parte del código.

---

## 1.2 Arquitectura actual

### 1.2.1 Estructura de carpetas

```
lib/
├── main.dart                       # CherryApp: providers, blocs, MaterialApp duplicado
├── bloc/
│   ├── bloc/                       # IDCBloc, AlbumBloc, SongAlbumBloc, ChangeLogBloc,
│   │                               # ThemeBloc, AudioPlayerBloc, AudioCurrentBloc (comentado)
│   ├── provider/                   # push_notification_provider.dart (vacío)
│   └── repository/                 # IDCRepository (API), AudioPlayerRepository (+InMemory)
├── generals/
│   ├── features/                   # eventos/estados genéricos de request y tema
│   └── ui/screens/                 # splash, main, tab_navigator, settings, about, changelog, menu (muerto)
├── player/
│   ├── features/                   # AudioPlayerEvent / AudioPlayerState
│   ├── models/                     # Song, Collection, Tag, AudioPlayerModel (+Factory mock)
│   └── ui/                         # anims, screens (home, album, collections, player, tabs), widgets
├── ui/widgets/songItem.dart        # archivo vacío (0 bytes)
└── utils/                          # url, routes, functions, theme, colors, anims, widgets
```

Organización **por tipo técnico parcialmente mezclada con feature** (`generals/` y `player/`), sin capa de dominio ni límites de módulo. **[Código]**

### 1.2.2 Patrones y responsabilidades

| Aspecto | Implementación actual | Evidencia | Observación |
|---|---|---|---|
| Estado | BLoC clásico (`mapEventToState`, `yield`) con 6 blocs globales en `MultiBlocProvider` | `lib/main.dart:77-108` | 3 blocs duplican la misma lógica de fetch (`IDCBloc`, `AlbumBloc`, `ChangeLogBloc`) |
| Inyección | `MultiRepositoryProvider` con `IDCRepository` y `MyAudioPlayerRepository` | `lib/main.dart:68-76` | Sin interfaces para la API; sí para audio (`AudioPlayerRepository`) |
| Navegación | Rutas nombradas (`RouteIDC.generateRoute`) + `MaterialPageRoute` + `SizeRoute` + `BubbleBottomBar` con `PageView` sin swipe | `lib/utils/routes.dart:21-39`, `lib/generals/ui/screens/tab_navigator.dart:33-57` | Mezcla de estilos; sin deep links |
| Comunicación UI↔estado | `BlocBuilder`; despacho de eventos **dentro de `build`** | `lib/main.dart:111-113`, `principal_screen.dart:130`, `album_page.dart:67`, `player_page.dart:75-76` | Efectos secundarios en build; riesgo de bucles |
| Manejo de errores | El cliente devuelve mapas especiales (`{"interneet":"no"}`, `{"timeout":"exceeded"}`, `{"valido":0}`) o **devuelve la excepción como valor** | `lib/utils/url.dart:64-78` | Los blocs hacen `catch(_)` genérico → `RequestError`; la UI muestra `Text("Error")` sin reintento |
| Persistencia local | `SharedPreferences`: claves `theme`, `accentColor` (lectura/escritura) y `token_user` (solo lectura) | `lib/bloc/repository/idc_api.dart:21,51,75-81` | Sin base de datos, sin caché de respuestas |
| Autenticación | **No existe.** Solo se lee `token_user`, que nadie escribe; condición invertida al enviarlo | `idc_api.dart:23-26`, `main_screen.dart:18-19` (TODO) | Abandonada |
| Sesiones | No existen | — | — |
| Servicios externos | Backend PHP propio (`webservice.php`), GitHub raw (changelog), tiendas, WhatsApp, mail | `lib/utils/url.dart:9-23` | Ver documento 02 |
| Segundo plano | Solo lo que ofrece `assets_audio_player` con `showNotification: true`; sin `UIBackgroundModes` ni foreground service | `AudioPlayerBloc.dart:121,142,157`, `Info.plist`, `AndroidManifest.xml` | iOS detendrá el audio al bloquear pantalla |

### 1.2.3 Diagrama de arquitectura actual

```mermaid
flowchart TB
  subgraph UI["Presentación (Widgets)"]
    SP[SplashPage] --> TN[TabNavigator]
    TN --> HOME[PrinciapalScreen]
    TN --> DL["MusicPage (Descargas) - vacío"]
    TN --> FAV["FavoritePage - vacío"]
    TN --> SET[SettingsScreen]
    HOME --> ALBS[AlbumsCarousel] --> COLL[CarouselCollection] --> ALB[AlbumPage]
    HOME --> FY[ForYouCarousel] --> SI[songItem] --> PP[PlayerPage]
    SET --> ABOUT[AboutScreen] --> CL[ChangelogList]
  end
  subgraph BLOC["Estado (flutter_bloc)"]
    IDCB[IDCBloc]
    ALBB[AlbumBloc]
    SAB[SongAlbumBloc]
    CLB[ChangeLogBloc]
    THB[ThemeBloc]
    APB[AudioPlayerBloc]
  end
  subgraph REPO["Repositorios"]
    IDCR[IDCRepository]
    APR["MyAudioPlayerRepository (memoria)"]
  end
  subgraph INFRA["Infraestructura"]
    CONN["Connection (http POST + Dio GET)"]
    SPF[(SharedPreferences)]
    AAP["AssetsAudioPlayer.newPlayer()"]
  end
  subgraph EXT["Externos"]
    WS["idcrom.homelandplanet.com/webservice.php"]
    GH["raw.githubusercontent.com CHANGELOG.md"]
    MEDIA["Audio e imágenes {base}/{path}"]
  end
  HOME --> IDCB
  COLL --> ALBB
  ALB --> SAB
  CL --> CLB
  SET --> THB
  PP --> APB
  IDCB & ALBB & SAB & CLB --> IDCR
  THB --> IDCR
  APB --> APR --> IDCR
  APB --> AAP --> MEDIA
  IDCR --> CONN --> WS
  CONN --> GH
  IDCR --> SPF
  THB --> SPF
```

---

## 1.3 Inventario funcional

Leyenda de estado: **Completa**, **Parcial**, **Stub** (control visible sin lógica), **Placeholder** (pantalla vacía), **Abandonada** (código comentado o vacío), **Inexistente**.

| ID | Funcionalidad | Descripción | Estado | Pantalla | Dependencias | Evidencia | Observaciones |
|---|---|---|---|---|---|---|---|
| FT-FUNC-001 | Splash | Logo + texto "IDC Music / Para ti", 2 s, botón Skip, bloquea atrás | Completa [Código] | FT-SCR-001 | — | `splash_page.dart:17,31-32,55-58,87-90` | No precarga datos |
| FT-FUNC-002 | Navegación por pestañas | 4 tabs: Online, Descargas, Favoritas, General | Completa [Código] | FT-SCR-003 | bubble_bottom_bar | `tab_navigator.dart:53-131` | Dos tabs llevan a pantallas vacías |
| FT-FUNC-003 | Catálogo: carrusel de álbumes | Lista horizontal de colecciones con "Ver todos" | Completa [Código] | FT-SCR-004 | FT-EP-002 | `album_carousel.dart:28-45` | "Albums" en inglés |
| FT-FUNC-004 | Catálogo: "Para ti" | Lista vertical de canciones (todas las activas) | Completa [Código] | FT-SCR-004 | FT-EP-001 | `for_you_carousel.dart:30-53` | "Ver todos" solo hace `print` (:33-36). No hay recomendación real |
| FT-FUNC-005 | Ver todos los álbumes | Grid 2 columnas de colecciones | Completa [Código] | FT-SCR-005 | FT-EP-002 | `collections_carousel.dart:82-88` | |
| FT-FUNC-006 | Detalle de álbum | Portada, título, botón Play, lista de pistas | **Parcial** [Código] | FT-SCR-006 | FT-EP-001 (idCollection) | `album_page.dart:77-122,160-173` | Lista devuelve `Container()`; Play con `onTap` vacío |
| FT-FUNC-007 | Reproducción por streaming | `Audio.network(song.path)` con metadatos | Parcial [Código] | FT-SCR-007 | assets_audio_player, FT-EP-003 | `functions.dart:162-176`, `AudioPlayerBloc.dart:114-162` | Una sola pista, no playlist |
| FT-FUNC-008 | Pausa / reanudar | `pause()` / `play()` | Parcial [Código] | FT-SCR-007 | | `AudioPlayerBloc.dart:127-149,164-171` | La UI pasa `isPlaying=false` fijo → el botón siempre reabre la pista (`player_page.dart:82,88,94`) |
| FT-FUNC-009 | Siguiente / anterior | `next()` / `previous()` | Stub [Código] | FT-SCR-007 | | `AudioPlayerBloc.dart:173-180` | Sin playlist abierta no tienen efecto; no emiten estado |
| FT-FUNC-010 | Barra de progreso / seek | Slider | Stub [Código] | FT-SCR-007 | | `player_carousel.dart:51-63` | Valor fijo 0.0, callbacks vacíos, tiempos "--:--" |
| FT-FUNC-011 | Reproducción aleatoria | Botón shuffle | Stub [Código] | FT-SCR-007 | | `player_page.dart:136-143` | `onPressed: () {}` |
| FT-FUNC-012 | Repetición | Botón repeat | Stub [Código] | FT-SCR-007 | | `player_carousel.dart:136-146` | Vacío |
| FT-FUNC-013 | Cola de reproducción | Botón "lista" | Stub [Código] | FT-SCR-007 | | `player_carousel.dart:79-89` | Vacío; la cola real no existe |
| FT-FUNC-014 | Favoritos | Pestaña + icono corazón | Placeholder [Código] | FT-SCR-009 | — | `favorite_page.dart:14-16`, `songItem.dart:73` | `Container()`; el corazón hace `print("press favorite")` |
| FT-FUNC-015 | Descargas | Pestaña + icono nube | Placeholder [Código] | FT-SCR-008 | — | `download_page.dart:21-23`, `player_page.dart:152-159` | Sin lógica; `path_provider` declarado sin uso |
| FT-FUNC-016 | Reproducción offline | — | Inexistente [Código] | — | — | grep `File`, `download` en `lib/` | |
| FT-FUNC-017 | Búsqueda | Campo "Buscar" en Home | Stub [Código] | FT-SCR-004 | — | `principal_screen.dart:86-107`; `search.dart` (no usado) | `onChanged`/`onSubmitted` vacíos; la API sí acepta `titleResource`, `nameAuthor`, `nameTag` (`idc_api.dart:27-41`) |
| FT-FUNC-018 | Notificación de reproducción | `showNotification: true` | Parcial [No verificable] | SO | assets_audio_player | `AudioPlayerBloc.dart:121,142,157`; `main.dart:33-36` | Sin `UIBackgroundModes` iOS ni servicio Android; comportamiento real no verificado |
| FT-FUNC-019 | Pausa al desconectar auriculares | `HeadPhoneStrategy.pauseOnUnplug` | Parcial [Código] | SO | | `AudioPlayerBloc.dart:143-144` | Solo en una de tres ramas de `open()` |
| FT-FUNC-020 | Modo oscuro | Switch en Ajustes | Completa [Código] | FT-SCR-010 | ThemeBloc, SharedPreferences | `settings_screen.dart:80-116`, `theme_change_bloc.dart` | Dos estados iniciales distintos (claro en `initialState`, oscuro si no hay preferencia) |
| FT-FUNC-021 | Color de acento | 19 colores `Colors.primaries` | Completa [Código] | FT-SCR-010 | | `settings_screen.dart:144-187` | Persistido como hex en `accentColor` |
| FT-FUNC-022 | Persistencia de preferencias | `theme`, `accentColor` | Completa [Código] | — | SharedPreferences | `idc_api.dart:75-81` | `int.parse(null)` si falta `accentColor` (`theme_change_bloc.dart:31`) |
| FT-FUNC-023 | Información de la app | Versión, enlaces, créditos | Completa [Código] | FT-SCR-011 | package_info | `about.dart:53-180` | Texto placeholder "Agradecimiento especial hacia" ×4 (:175) |
| FT-FUNC-024 | Changelog remoto | Markdown desde GitHub raw | Completa [Código] + [Ejecución: HTTP 200] | FT-SCR-012 | FT-EP-004, dio, flutter_markdown | `changelog.dart:58-77`, `idc_api.dart:11-14` | El archivo remoto describe otra app |
| FT-FUNC-025 | Enlaces externos | Play Store, App Store, autor, WhatsApp, mail | Completa [Código] | FT-SCR-011 | flutter_web_browser, flutter_mailer | `about.dart:64-161`, `url.dart:14-23` | `Url.playStore` apunta a un applicationId distinto del real |
| FT-FUNC-026 | Pull-to-refresh | `RefreshIndicator` en Home y Álbumes | Parcial [Código] | FT-SCR-004/005 | | `principal_screen.dart:125-126,169-171` | En estado de error la vista no es scrollable → no se puede refrescar |
| FT-FUNC-027 | Mini player persistente | `PlayerWidget` + `_showPlayer` | Abandonada [Código] | FT-SCR-004 | | `principal_screen.dart:158-161` (comentado), `PlayerWidget.dart` | |
| FT-FUNC-028 | Login / registro / perfil / recuperación | — | Abandonada [Código] | FT-SCR-002 | | `main_screen.dart:18-19` (`logged` leído, TODO), `idc_api.dart:21` (`token_user`) | Nunca se escribe el token |
| FT-FUNC-029 | Notificaciones push | — | Abandonada [Código] | — | | `push_notification_provider.dart` (0 bytes) | Sin Firebase |
| FT-FUNC-030 | Comprobación de conectividad | DNS a `google.com` antes de cada POST | Completa [Código] | — | dart:io | `url.dart:54,76-78` | Clave `"interneet"` con typo; latencia extra por petición |
| FT-FUNC-031 | Animación de disco giratorio | `RotateRecord` / `RotatePlayer` | Completa [Código] | FT-SCR-004/007 | | `record_anim.dart`, `player_anim.dart`, `player_page.dart:40-50` | En Home usa una imagen remota fija (`functions.dart:63`) |
| FT-FUNC-032 | Diálogo de sponsors / presentación | "Regístrate en la app", lista de patrocinadores | Completa [Código] | FT-SCR-011 | | `dialog_presentation.dart:5-8,22-47` | `.home` sin uso; nombres personales hardcodeados |

Funcionalidades investigadas y **no encontradas** [Código]: perfil de usuario, recuperación de contraseña, artistas como entidad navegable (solo `fullname` en canciones/colecciones), géneros (solo `tags` en el modelo, sin UI), historial, playlists de usuario, letras, recomendaciones reales, radio/en vivo, compartir, configuración de calidad de audio, suscripciones/monetización, analítica, crash reporting.

---

## 1.4 Flujos de usuario

### 1.4.1 Inventario de pantallas (resumen; detalle UX en documento 03)

| ID | Pantalla | Clase / archivo | Ruta |
|---|---|---|---|
| FT-SCR-001 | Splash | `SplashPage` / `generals/ui/screens/splash_page.dart` | `splash` (inicial) |
| FT-SCR-002 | Decisor de raíz | `MainScreen` / `generals/ui/screens/main_screen.dart` | `/` |
| FT-SCR-003 | Contenedor de pestañas | `TabNavigator` / `generals/ui/screens/tab_navigator.dart` | dentro de `/` |
| FT-SCR-004 | Home "Online" | `PrinciapalScreen` / `player/ui/screens/tab/principal_screen.dart` | tab 0 |
| FT-SCR-005 | Todos los álbumes | `CarouselCollection` / `player/ui/screens/collections_carousel.dart` | `allCollections` |
| FT-SCR-006 | Detalle de álbum | `AlbumPage` / `player/ui/screens/album_page.dart` | `SizeRoute` |
| FT-SCR-007 | Reproductor | `PlayerPage` / `player/ui/screens/player_page.dart` | `MaterialPageRoute` |
| FT-SCR-008 | Descargas | `MusicPage` / `player/ui/screens/tab/download_page.dart` | tab 1 |
| FT-SCR-009 | Favoritas | `FavoritePage` / `player/ui/screens/tab/favorite_page.dart` | tab 2 |
| FT-SCR-010 | Ajustes "General" | `SettingsScreen` / `generals/ui/screens/tab/settings_screen.dart` | tab 3 |
| FT-SCR-011 | Información | `AboutScreen` / `generals/ui/screens/about.dart` | `/about` |
| FT-SCR-012 | Changelog | `ChangelogList` / `generals/ui/screens/changelog.dart` | `/changelog` |
| FT-SCR-013 | Menú antiguo (muerto) | `MenuScreen` / `generals/ui/screens/menu_screen.dart` | sin ruta |

### 1.4.2 Flujo principal: abrir la app y reproducir una canción

```mermaid
sequenceDiagram
  actor U as Usuario
  participant S as SplashPage
  participant M as MainScreen
  participant H as Home (PrinciapalScreen)
  participant B as IDCBloc
  participant R as IDCRepository
  participant C as Connection
  participant WS as webservice.php
  participant P as PlayerPage
  participant AB as AudioPlayerBloc
  participant AAP as AssetsAudioPlayer

  U->>S: abre la app
  S->>S: animación 2 s (o Skip)
  S->>M: pushReplacementNamed('/')
  M->>M: lee prefs "logged" (sin uso)
  M->>H: TabNavigator tab 0
  H->>B: add(FetchFirstPagePlayer) [en build]
  B-->>H: RequestLoading (spinner)
  B->>R: fetchSongs()
  R->>C: con("songs", {active:Y})
  C->>C: DNS lookup google.com
  C->>WS: POST o,f,m,active (30 s timeout)
  WS-->>C: JSON {valido, razon?, resources[]}
  B->>R: fetchCollections()
  R->>C: con("collections", {})
  C->>WS: POST
  WS-->>C: JSON {detailCollections[]}
  B-->>H: RequestLoadedDual(songs, collections)
  H->>H: AlbumsCarousel + ForYouCarousel
  U->>H: toca una canción (songItem)
  H->>P: push(PlayerPage(song, playlist))
  P->>AB: add(InitializeAudio("0")) [en build]
  AB->>R: getAll() -> fetchSongs() (red otra vez)
  AB-->>P: AudioPlayerReady(lista)
  U->>P: toca play
  P->>AB: TriggeredPlayAudio(model)
  AB->>AAP: open(Audio.network(path), showNotification)
  AAP-->>AB: playerState=play
  AB->>R: getAll() (red otra vez)
  AB-->>P: AudioPlayerPlaying
```

Condiciones, validaciones y escenarios:

| Aspecto | Comportamiento actual | Evidencia |
|---|---|---|
| Condición inicial | Conexión a Internet; no requiere sesión | `url.dart:54` |
| Validaciones | Ninguna sobre la entrada del usuario (no hay formularios) | — |
| Reglas de negocio | Solo canciones `active=Y`; token enviado solo si está vacío (bug) | `idc_api.dart:23-26,43` |
| Escenario sin red | `{"interneet":"no"}` → `RequestLoaded` → `_getBody` lee `valido` → muestra `Text("Error")` o `razon` nula | `url.dart:76-78`, `principal_screen.dart:185-188` |
| Timeout 30 s | `{"timeout":"exceeded"}` → mismo camino | `url.dart:68-70` |
| HTTP ≠ 200 | `{"valido":0}` → "Error" | `url.dart:64-66` |
| Excepción genérica | Se devuelve el objeto `Exception` como si fuera un `Map` → fallo de tipo en el bloc → `RequestError` | `url.dart:71-73` |
| Error de reproducción | No capturado; `AudioPlayerFailure` nunca se emite | `AudioPlayerState.dart:50-58` |
| Resultado esperado | Audio sonando, notificación del sistema (no verificado), disco girando | `player_page.dart:85` |

### 1.4.3 Flujo: cambiar tema

```mermaid
flowchart LR
  A[Tab General] --> B{Switch Modo oscuro / color}
  B -->|ThemeChanged| C[ThemeBloc]
  C --> D[setThemePreferences: prefs theme + accentColor hex]
  C --> E[emit ThemeState dark/light con accent]
  E --> F[MaterialApp reconstruye con themeData]
  G[Arranque] -->|ThemeStateInitial en build| H[ThemeGet]
  H --> I{prefs theme vacío?}
  I -->|sí| J[tema oscuro por defecto]
  I -->|no| K["int.parse accentColor: lanza si es null"]
```

Evidencia: `theme_change_bloc.dart:26-57`, `main.dart:109-129`, `settings_screen.dart:88-112,163-172`.

### 1.4.4 Flujo: información y contacto

Ajustes → "Información del app" (`/about`) → Versión (`/changelog`, Markdown remoto) · "¿Disfrutando de la app?" (tienda según plataforma) · Autor (tienda del autor) · Sponsor / Iglesia de Cristo GT (diálogo → WhatsApp) · "Envíame un correo" (`FlutterMailer`, con comprobación de disponibilidad en iOS). Evidencia: `about.dart:53-180`.

### 1.4.5 Flujos inexistentes o rotos

- Álbum → lista de pistas → reproducir: **roto** (lista vacía, Play vacío). `album_page.dart:98-100,160-173`.
- Buscar: **inexistente**. `principal_screen.dart:92-97`.
- Descargas / Favoritas: pantallas en blanco.
- Reproductor → siguiente/anterior/seek/shuffle/repeat/cola: sin efecto.

---

## 1.5 Motor de reproducción musical

| Pregunta | Hallazgo | Evidencia | Clasificación |
|---|---|---|---|
| Librería | `assets_audio_player` (no declarada); `audioplayers` declarado pero sin uso | `AudioPlayerBloc.dart:1`, `pubspec.yaml:35` | [Código] |
| Instancia | Una por app: `AssetsAudioPlayer.newPlayer()` inyectada en `AudioPlayerBloc`; `dispose()` en `close()` | `main.dart:82-87`, `AudioPlayerBloc.dart:60-66` | [Código] |
| URL de reproducción | `Song.path` = `${Url.getURL()}/${json["path"]}`; si el backend ya devuelve URL absoluta se duplica el esquema | `songs_model.dart:47` | [Código] |
| Inicialización | `open(audio, showNotification: true)` al pulsar play; estado `Initial` → `Ready` requiere `InitializeAudio` que descarga toda la lista | `AudioPlayerBloc.dart:28-31,114-125` | [Código] |
| Formatos | Los que soporte la plataforma vía la librería (ExoPlayer/AVPlayer). El modelo tiene `sourcetype` pero no se usa | `songs_model.dart:24` | [Inferido] |
| Streaming | HTTP progresivo (`Audio.network`). Sin HLS/DASH ni streaming adaptativo | `functions.dart:166` | [Código] |
| Buffering | No gestionado; sin estado de buffering en UI | grep `buffer` | [Código] |
| Cola | **No existe.** Se abre una pista suelta; `next()`/`previous()` operan sobre una playlist que nunca se abre. El diseño con `Playlist` + `LoopMode.playlist` está en `AudioCurrentBloc.dart`, completamente comentado (líneas 1–265) | `AudioPlayerBloc.dart:173-180`, `AudioCurrentBloc.dart:1,265` | [Código] |
| Estado de reproducción | `AudioPlayerBloc` escucha `playerState` y re-descarga la lista completa de canciones en **cada** play/pause/stop | `AudioPlayerBloc.dart:16-21,82-112` | [Código] |
| Cambio de canción | Al pulsar play estando `Playing`, se hace `open()` de nuevo (reinicia la pista aunque sea la misma) | `AudioPlayerBloc.dart:151-161` | [Código] |
| Segundo plano | Android: Manifest solo `INTERNET`; sin `FOREGROUND_SERVICE`/`WAKE_LOCK`; iOS: sin `UIBackgroundModes: audio` → **el audio se detiene al bloquear/salir en iOS** | `AndroidManifest.xml:8`, `Info.plist` | [Código] + [Inferido] |
| Interrupciones / llamadas / audio focus | No gestionadas explícitamente; depende de la librería. `respectSilentMode` y `pauseOnUnplug` solo en una rama | `AudioPlayerBloc.dart:143-144` | [Código] |
| Bluetooth / pantalla bloqueada | Solo vía notificación de la librería (`showNotification`); `setupNotificationsOpenAction` devuelve `true` sin acción | `main.dart:33-36` | [No verificable] |
| Pérdida de conexión | Sin manejo; sin `onErrorDo`; sin reintentos | grep | [Código] |
| Descargas / caché de audio | Inexistentes; solo caché de imágenes (`cached_network_image`) | `functions.dart:22` | [Código] |
| Recuperación tras cerrar | Ninguna: ni pista ni posición se persisten | `AudioPlayerBloc.dart:16,24` | [Código] |
| UI | Pantalla completa `PlayerPage`; sin mini player activo; slider y tiempos fijos; 5 botones stub | `player_carousel.dart`, `player_page.dart` | [Código] |
| Mantenimiento de la librería | `assets_audio_player` 3.1.1, última publicación 2023-08-30 (consulta 2026-12-22) | pub.dev | [Ejecución] |

### Diagrama de estados real del AudioPlayerBloc

```mermaid
stateDiagram-v2
  [*] --> Initial
  Initial --> Ready: InitializeAudio / getAll()
  Ready --> Playing: TriggeredPlayAudio / open()
  Playing --> Paused: TriggeredPauseAudio / pause()
  Paused --> Playing: TriggeredPlayAudio mismo id / play()
  Paused --> Playing: TriggeredPlayAudio otro id / open()
  Playing --> Playing: TriggeredPlayAudio / open() de nuevo
  Playing --> Ready: AudioStopped
  Paused --> Ready: AudioStopped
  note right of Playing
    AudioPlayed/AudioPaused desde el stream
    vuelven a llamar getAll() (red)
  end note
```

**Limitaciones y riesgos técnicos (resumen):** motor sin cola, sin seek, sin background en iOS, sin manejo de errores, una petición de red por cada cambio de estado, librería sin mantenimiento desde 2023, condición de carrera entre `getAll()` concurrentes sobre una lista compartida (`InMemoryAudioPlayerRepository.dart:21-48`), `firstWhere` sin `orElse` (`AudioPlayerBloc.dart:89,100`), `indexWhere` = -1 sin control (`InMemoryAudioPlayerRepository.dart:39`).

---

## 1.6 Modelo de datos

### 1.6.1 Modelos de dominio / DTO (son la misma clase)

| Clase | Archivo | Campos (tipo ← campo JSON) | Notas |
|---|---|---|---|
| `SongModel` | `player/models/songs_model.dart:4-13` | `songs: List<Song>` ← `resources[]` | Envoltorio de respuesta |
| `Song` | `songs_model.dart:16-56` | `fullname:String` ← `fullname` (autor) · `name_collection:String` · `title_resource:String` · `path:String` ← `{base}/path` · `duration:dynamic` · `id_resource:dynamic` · `sourcetype:String` · `id_collection:dynamic` · `active:dynamic` · `path_image:dynamic` ← `{base}/path_image` · `tags:List<Tag>` ← `tags[]` | `tags` null → excepción (:54). Sin `toJson`. Tipos `dynamic` para ids |
| `Tag` | `songs_model.dart:58-72` | `id_tag:dynamic`, `name_tag:dynamic` | Sin UI que lo use |
| `CollectionModel` | `player/models/collections_model.dart:3-21` | `collections` ← `detailCollections[]` (fromJson) o `resources[]` (fromJsonCollection) | Dos formas de respuesta |
| `Collection` | `collections_model.dart:23-48` | `id:dynamic` · `name_collection:String` · `release_date:String` · `id_Autor:dynamic` · `path_image:String` ← `{base}/path_image` · `fullname:String` (autor) | Equivale a "álbum" |
| `AudioPlayerModel` | `player/models/AudioPlayerModel.dart` | `id:String`, `audio:Audio` (assets_audio_player), `isPlaying:bool` | Acopla dominio con la librería de audio |
| `AudioPlayerModelFactory` | `player/models/AudioPlayerModelFactory.dart` | Mock: `assets/audios/country.mp3` + `country.jpg` (inexistente) | Código muerto |

### 1.6.2 Entidades locales persistidas

| Clave SharedPreferences | Tipo | Escritura | Lectura |
|---|---|---|---|
| `theme` | `"light"`/`"dark"` | `idc_api.dart:78` | `theme_change_bloc.dart:28` |
| `accentColor` | hex ARGB sin prefijo (`ff6990af`) | `idc_api.dart:79` | `theme_change_bloc.dart:29-31` |
| `token_user` | String | **nunca** | `idc_api.dart:21,51` |
| `logged` | bool | **nunca** | `main_screen.dart:18` |

No existe base de datos local, ni caché de respuestas, ni sincronización. **[Código]**

### 1.6.3 Diagrama entidad-relación (inferido del cliente)

```mermaid
erDiagram
  AUTHOR ||--o{ COLLECTION : "id_Autor / fullname"
  COLLECTION ||--o{ SONG : "id_collection / name_collection"
  SONG }o--o{ TAG : "tags[]"
  AUTHOR {
    dynamic id_Autor
    string fullname
  }
  COLLECTION {
    dynamic id PK
    string name_collection
    string release_date
    string path_image
  }
  SONG {
    dynamic id_resource PK
    string title_resource
    string path
    string path_image
    dynamic duration
    string sourcetype
    dynamic active
  }
  TAG {
    dynamic id_tag PK
    dynamic name_tag
  }
```

`AUTHOR` no existe como clase en el cliente; se infiere de `id_Autor`/`fullname` desnormalizados en `Collection` y `Song`. **[Inferido]**

---

## 1.7 Deuda técnica

Escala: Severidad (Crítica/Alta/Media/Baja) · Impacto · Riesgo · Complejidad de resolución (en la base actual) · Prioridad.

| ID | Problema | Categoría | Evidencia | Sev. | Impacto | Riesgo | Complejidad | Prioridad |
|---|---|---|---|---|---|---|---|---|
| FT-DEBT-001 | Dependencias importadas no declaradas (`flutter_bloc`, `assets_audio_player`, `equatable`, `intl`): el proyecto no compila | Build | §1.1.2 | Crítica | Bloqueante | Alto | Media | P0 |
| FT-DEBT-002 | Toolchain obsoleto: Dart 2.10 sin null safety, AGP 3.5, Gradle 5.6, jcenter, targetSdk 28, iOS 8.0 | Plataforma | §1.1.3 | Crítica | No publicable | Alto | Muy alta | P0 |
| FT-DEBT-003 | Backend no verificable: certificado TLS de otro dominio (`acp.org.gt`) e interstitial anti-bot | Infraestructura | doc 02 §2.4 | Crítica | App sin catálogo | Alto | Externa | P0 |
| FT-DEBT-004 | Sin `UIBackgroundModes: audio` ni foreground service: el audio se detiene al bloquear en iOS | Audio | `Info.plist`, `AndroidManifest.xml` | Alta | UX central rota | Alto | Baja (config) | P0 |
| FT-DEBT-005 | Motor de audio sin cola, seek, shuffle, repeat; `AudioCurrentBloc` comentado | Audio | §1.5 | Alta | Funcionalidad | Medio | Alta | P1 |
| FT-DEBT-006 | Petición de red completa en cada play/pause/stop (`getAll()`) | Rendimiento | `AudioPlayerBloc.dart:83,94,105` | Alta | Latencia, datos | Medio | Media | P1 |
| FT-DEBT-007 | Release firmado con clave debug | Seguridad/Release | `build.gradle:63` | Alta | No publicable | Alto | Baja | P0 |
| FT-DEBT-008 | `usesCleartextTraffic=true` | Seguridad | `AndroidManifest.xml:13` | Media | MITM | Medio | Baja | P1 |
| FT-DEBT-009 | Errores devueltos como valores; excepción devuelta como `Map` | Robustez | `url.dart:64-78` | Alta | Crashes | Alto | Media | P1 |
| FT-DEBT-010 | Despacho de eventos y `forward()` dentro de `build` | Arquitectura | `main.dart:111`, `principal_screen.dart:130`, `album_page.dart:67`, `player_page.dart:75,85` | Media | Bucles, rebuilds | Medio | Media | P1 |
| FT-DEBT-011 | Tres blocs duplicados (`IDCBloc`, `AlbumBloc`, `ChangeLogBloc`) | Mantenibilidad | §1.2.2 | Media | Duplicación | Bajo | Baja | P2 |
| FT-DEBT-012 | Pantallas placeholder en pestañas principales (Descargas, Favoritas) | Producto | `download_page.dart`, `favorite_page.dart` | Alta | Confianza del usuario | Medio | Alta (features) | P1 |
| FT-DEBT-013 | Búsqueda sin implementar; `search.dart` muerto | Producto | `principal_screen.dart:92-97` | Alta | Descubrimiento | Medio | Media | P1 |
| FT-DEBT-014 | Detalle de álbum sin lista de pistas ni Play | Producto | `album_page.dart:98-100,160-173` | Alta | Flujo principal roto | Alto | Media | P1 |
| FT-DEBT-015 | `textScaleFactor: 1.0` forzado; sin `Semantics`/`tooltip` | Accesibilidad | `main.dart:125,140` | Media | Accesibilidad | Medio | Baja | P2 |
| FT-DEBT-016 | Textos hardcodeados; mezcla español/inglés; sin i18n | UX | §1.1.1 | Media | Calidad | Bajo | Media | P2 |
| FT-DEBT-017 | Prints de depuración y lenguaje ofensivo en producción | Calidad | `principal_screen.dart:116`, `player_page.dart:86,91`, 15+ `print` | Media | Reputación, logs | Medio | Baja | P1 |
| FT-DEBT-018 | ~37 MB de assets no referenciados (2 mp3 de prueba, 4 jpg); fuentes presentes no declaradas (Nunito usada sin declarar) | Tamaño de app | doc 06 §6.1 | Media | Peso del binario | Bajo | Baja | P2 |
| FT-DEBT-019 | Assets referenciados inexistentes (`title.png`, `place_holder.jpg`, `country.jpg`, fuente `ProductSans`) | Robustez | `routes.dart:47`, `functions.dart:31,35`, `changelog.dart:70` | Media | Crash en ruta de error | Medio | Baja | P1 |
| FT-DEBT-020 | Datos personales hardcodeados (teléfono WhatsApp, correo, nombres de sponsors) | Privacidad | `url.dart:16,22`, `dialog_presentation.dart:5-8` | Media | Exposición | Medio | Baja | P1 |
| FT-DEBT-021 | Bug lógico: token enviado solo si está vacío | Lógica | `idc_api.dart:24` | Baja (auth inexistente) | — | Bajo | Baja | P3 |
| FT-DEBT-022 | Color con 9 dígitos hex (`0xFFFFBC02D`) y constantes sin uso | Calidad | `colors.dart:11,24` | Baja | — | Bajo | Baja | P3 |
| FT-DEBT-023 | Sin tests, sin lint, sin CI | Proceso | §1.1.1 | Alta | Regresiones | Alto | Media | P1 |
| FT-DEBT-024 | Árbol de trabajo sin commit (migración provider→bloc), HEAD detached, `Url.playStore` con applicationId incorrecto | Gestión | `git status`, `url.dart:17` | Media | Pérdida de trabajo | Medio | Baja | P1 |

**Lectura global:** la deuda no es incremental sino estructural. Cuatro ítems P0 (compilación, toolchain, backend, background audio) impiden incluso ejecutar la app hoy; corregirlos exige reescribir la mayor parte del código Dart y del proyecto nativo. Esto fundamenta la recomendación de reconstrucción del documento 00.
