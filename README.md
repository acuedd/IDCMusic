<p align="center">
  <img src="idcmusic/assets/icons/launcher/icon_1024.png" alt="Acaplayer" width="128">
</p>

<h1 align="center">Acaplayer</h1>

<p align="center">
  <strong>Música cristiana a capela, sin cuenta y sin anuncios.</strong><br>
  Reproductor de los cantos de la Iglesia de Cristo para teléfonos y tablets Android, pensado para escuchar, ensayar y compartir, también sin conexión.
</p>

<p align="center">
  <a href="https://play.google.com/store/apps/details?id=gt.com.acuedd.idcmusic"><img alt="Google Play" src="https://img.shields.io/badge/Google%20Play-Acaplayer-414141?logo=googleplay&logoColor=white"></a>
  <img alt="Versión" src="https://img.shields.io/badge/versión-4.5.1-E8702A">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-stable-02569B?logo=flutter&logoColor=white">
  <img alt="Android" src="https://img.shields.io/badge/Android-7.0%2B%20(API%2024)-3DDC84?logo=android&logoColor=white">
  <img alt="Android Auto" src="https://img.shields.io/badge/Android%20Auto-sí-3DDC84?logo=android&logoColor=white">
  <a href="LICENSE"><img alt="Licencia MIT" src="https://img.shields.io/badge/licencia-MIT-blue"></a>
</p>

<p align="center">
  <a href="#qué-hace">Qué hace</a> ·
  <a href="#principios">Principios</a> ·
  <a href="#arquitectura">Arquitectura</a> ·
  <a href="#empezar">Empezar</a> ·
  <a href="#flujo-de-trabajo">Flujo de trabajo</a> ·
  <a href="#release">Release</a> ·
  <a href="#historial">Historial</a>
</p>

---

Acaplayer toma el catálogo de [acaplayer.info](https://acaplayer.info) y guarda todo lo personal en el teléfono: descargas, letras, listas, historial, notas, progreso de ensayo. No pide cuenta, no muestra anuncios y no envía datos a terceros. El código de la app vive en [`idcmusic/`](idcmusic/) y su [README](idcmusic/README.md) es la guía técnica (comandos, arquitectura, convenciones); los cambios por versión están en [`idcmusic/CHANGELOG.md`](idcmusic/CHANGELOG.md), que la app muestra como «Novedades».

## Qué hace

| Área | Funciones |
|---|---|
| **Catálogo** | Álbumes, artistas, temas y novedades. Se indexa al cargar y se guarda en caché para arrancar sin red. Los nombres se sanean al indexar: puntuación suelta, duplicados y variantes de un mismo artista se unifican. |
| **Reproductor** | Cola, aleatorio, repetición, ±10 s, velocidad fina, tono en semitonos independiente de la velocidad, tramo A–B, fundido entre canciones, ecualizador de Android, temporizador y radio al terminar la cola. Portada a pantalla completa y controles en la notificación, en la pantalla de bloqueo y en Android Auto. |
| **Biblioteca local** | Favoritas, descargas (con límite a wifi), listas propias y compartidas por enlace, listas inteligentes, historial y estadísticas de escucha, notas por canción y letras guardadas sin conexión. Respaldo y restauración en un solo archivo. |
| **Práctica coral** | Pistas «vox estudio» por voz (soprano, contralto, tenor, bajo) con bucle, cuenta de entrada y secciones guardadas. |
| **Modo ensayo** | Pensado para coros y agrupaciones: mezclador de voces sincronizadas con volumen, solo y silencio por voz; planes de ensayo; progreso por canto y voz; repertorios compartidos por enlace; partituras en PDF o imagen asociadas a cada canto. |
| **Mensaje del día** | Un mensaje y una cita por día con una canción sugerida, reflexión y devocional musical, notificación diaria opcional y widget de pantalla de inicio con portada, mascota animada y controles de reproducción. |
| **Compartir** | Enlaces `https://acaplayer.info/s/<id>` que abren la app directamente, y «Compartir como estado»: imagen 9:16 o vídeo de 20 s con la portada y el canto, listo para Instagram, Facebook o WhatsApp. |
| **Ajustes** | Tema claro y oscuro, color de acento, tipografía, texto grande y animaciones desactivables. «Invítame un café» vía Google Play Billing. |
| **Tablets** | En iPad y tablets Android la navegación pasa a un riel lateral, la biblioteca muestra lista y detalle lado a lado y el reproductor suma un panel con letra, cola y notas. |

## Principios

- **Sin cuenta.** Nada que registrar, nada que recordar. La app funciona desde el primer arranque.
- **Sin anuncios ni rastreo.** El único ingreso es el café voluntario a través de Play Billing.
- **Primero sin conexión.** El catálogo se cachea, las descargas y letras quedan en el dispositivo, y los datos personales se respaldan en un archivo que el usuario controla.
- **Hecha para ensayar.** Velocidad, tono, A–B, voces separadas y planes de ensayo son funciones de primera clase, no añadidos.
- **En español.** Interfaz, código, commits y documentación.

## Arquitectura

Flutter con `provider` para el estado, `just_audio` + `audio_service` para el motor de audio y la sesión multimedia, y persistencia local en `SharedPreferences` y archivos JSON dentro de los documentos de la app. Sin autenticación ni base de datos remota. El detalle por capas, el arranque, el flujo del catálogo y las integraciones nativas están en el [README de `idcmusic/`](idcmusic/README.md#arquitectura).

```mermaid
flowchart LR
  subgraph Backend["acaplayer.info"]
    WS[webservice.php]
    S["/s/&lt;id&gt; · assetlinks.json"]
  end

  subgraph App["Acaplayer (Flutter)"]
    UI[ui/ páginas y widgets]
    M[model/ catálogo, biblioteca, ensayo]
    P[player/ audio, sesión, Android Auto]
    SV[service/ notificaciones, deep links, respaldo, widget]
    ST[(SharedPreferences + JSON local)]
  end

  WS -->|JSON| M
  S -->|app links| SV
  UI --> M --> P
  UI --> SV
  M <--> ST
  P -->|audio_service| OS[Notificación · Bloqueo · Android Auto]
  SV -->|canal nativo| W[Widget de inicio]
```

El contrato del backend (`webservice.php`) es externo y la app se adapta a lo que devuelve; para desarrollar sin tocar el servidor hay un [mock en Python](tools/mock-backend/README.md).

### Estructura del repositorio

```
.
├── idcmusic/                 La app Flutter (ver su README)
│   ├── lib/
│   │   ├── config/           Rutas, red, almacenamiento, providers de ensayo
│   │   ├── model/            Catálogo e índices, favoritas, descargas, listas, historial,
│   │   │                     práctica coral, planes, repertorios, partituras, mensaje del día
│   │   ├── player/           audio/ (just_audio, sesión), car/ (Android Auto), rehearsal/ (mezclador)
│   │   ├── provider/         Base de ViewState para los modelos de pantalla
│   │   ├── service/          Notificaciones, deep links, respaldo, widget, compartir como estado
│   │   ├── ui/               Páginas (tab/, library/, rehearsal/, settings/), widgets y helpers
│   │   └── utils/            Adaptación a tablets, colores, háptica, texto, trabajo fuera del hilo
│   ├── android/              Proyecto Android: widget de inicio, codificador de vídeo, Auto
│   ├── ios/                  Proyecto iOS (iPhone y iPad): compila y se prueba, no se publica
│   ├── test/                 126 archivos por dominio: model, widgets, player, service, utils, network
│   ├── tools/deeplink-web/   Archivos a publicar en acaplayer.info para los enlaces de la app
│   └── CHANGELOG.md          Novedades por versión (la app lo muestra)
├── tools/mock-backend/       Servidor Python que imita webservice.php y sirve audio de prueba
├── AGENTS.md · CLAUDE.md     Reglas para agentes de IA que trabajan en el repo
└── LICENSE                   MIT
```

## Empezar

Requisitos: [fvm](https://fvm.app) con el canal `stable` de Flutter (ver `idcmusic/.fvmrc`), Android SDK con `cmdline-tools`, y un dispositivo o emulador Android (API 24 o superior). Para iOS, Xcode y una cuenta de desarrollo (la gratuita sirve para instalar en el propio dispositivo). La lista completa de comandos, variables `--dart-define` y recetas de `adb` está en el [README de `idcmusic/`](idcmusic/README.md#comandos).

<!-- nybo:managed:start:quick-start -->
## Quick Start

```sh
cd idcmusic
fvm flutter pub get
fvm flutter run            # dispositivo o emulador Android
fvm flutter test           # tests
fvm flutter analyze --no-pub
```
<!-- nybo:managed:end:quick-start -->

### Desarrollar contra el mock

El mock implementa el contrato de `webservice.php`, sirve pistas de prueba con un tic por segundo para comprobar la sincronía y permite forzar fallos (`500`, HTML, JSON inválido, respuesta lenta):

```sh
python3 tools/mock-backend/server.py 8787
cd idcmusic
fvm flutter run --dart-define=API_BASE=http://10.0.2.2:8787    # emulador Android
```

<!-- nybo:managed:start:stack-summary -->
## Stack

Flutter + SharedPreferences + archivos JSON en documentos de la app + ninguna auth
<!-- nybo:managed:end:stack-summary -->

| Capa | Paquetes principales |
|---|---|
| Estado | `provider` |
| Audio | `just_audio`, `audio_service`, `audio_session`, `rxdart` |
| Red y caché | `dio` (un solo cliente para API, descargas y portadas), `cached_network_image`, `flutter_cache_manager`, `connectivity_plus` |
| Persistencia | `shared_preferences`, `path_provider`, `file_picker` |
| Sistema | `flutter_local_notifications` + `timezone`, `app_links`, `share_plus`, `url_launcher`, `in_app_update`, `in_app_review`, `permission_handler`, `package_info_plus` |
| Apoyo | `in_app_purchase` (Google Play Billing) |
| Desarrollo | `flutter_lints`, `fake_async`, `flutter_launcher_icons`, `flutter_native_splash` |

## Flujo de trabajo

- Las features salen de `develop` en ramas `feat/<slug>` y vuelven a `develop` por pull request. `main` solo recibe PRs de release con tag `vX.Y.Z`.
- La verificación se acota al dominio tocado: los tests de esa carpeta más `fvm flutter analyze --no-pub`. La suite completa corre cuando el cambio cruza dominios.
- Textos de interfaz, comentarios, commits y documentación en español.
- Cada cambio visible para el usuario se anota en «Sin publicar» de [`idcmusic/CHANGELOG.md`](idcmusic/CHANGELOG.md) en el mismo PR.
- iOS: el proyecto compila y se prueba en iPhone/iPad con cuenta gratuita, pero no se publica en App Store. Las descargas en iOS solo se activan con `--dart-define=IOS_DOWNLOADS=true`.

## Release

```sh
cd idcmusic
fvm flutter build appbundle --release   # para Google Play (requiere cmdline-tools)
fvm flutter build apk --release         # para instalar con adb
```

La versión se fija en `idcmusic/pubspec.yaml` (`X.Y.Z+build`). `main` solo recibe PRs de release desde `develop`, con tag `vX.Y.Z`, y el bundle se construye desde el tag. La firma usa el keystore configurado en `android/key.properties`, que no se versiona (plantilla en `key.properties.example`). El `targetSdk` se mantiene en 36 por exigencia de Play; `compileSdk` puede ir por delante. Los pasos completos están en el [README de `idcmusic/`](idcmusic/README.md#release).

## Historial

El historial completo, desde la 0.1.0 de 2019 hasta hoy, está en [`idcmusic/CHANGELOG.md`](idcmusic/CHANGELOG.md). Las primeras versiones se publicaron como IDC Music; desde la 3.6 la app se llama Acaplayer y dejó de pedir cuenta.

## Licencia

[MIT](LICENSE) © 2020 acuedd. Los cantos pertenecen a sus autores e intérpretes y se distribuyen a través de acaplayer.info.
