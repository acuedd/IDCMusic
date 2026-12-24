# Acaplayer

Reproductor Android de cantos a capela de la Iglesia de Cristo. Sin cuenta, sin anuncios y pensado para funcionar sin conexión: el catálogo viene de acaplayer.info y todo lo personal (descargas, letras, listas, historial, notas) vive en el teléfono.

Publicada en Google Play como **Acaplayer** (paquete `gt.com.acuedd.idcmusic`). La versión actual está en `idcmusic/pubspec.yaml` y los cambios por versión en [idcmusic/CHANGELOG.md](idcmusic/CHANGELOG.md), que la app muestra en «Novedades».

## Qué hace

- **Catálogo**: álbumes, artistas, temas y novedades, indexados al cargar y con caché en disco para arrancar sin red. Los nombres se sanean al indexar (puntuación suelta, duplicados, variantes de un mismo artista).
- **Reproductor**: cola, aleatorio, repetición, ±10 s, velocidad fina, tono en semitonos independiente de la velocidad, tramo A–B para ensayar, fundido entre canciones, ecualizador de Android, temporizador y radio al terminar la cola. Portada a pantalla completa y controles en la notificación.
- **Biblioteca local**: favoritas, descargas (con límite a wifi), listas propias y compartidas por enlace, listas inteligentes, historial y estadísticas de escucha, notas por canción y letras guardadas sin conexión, respaldo y restauración en un archivo.
- **Práctica coral**: pistas «vox estudio» por voz para 13 cantos, con bucle, cuenta de entrada y secciones guardadas.
- **Mensaje del día**: un mensaje y una cita por día con una canción sugerida, notificación diaria opcional y widget de pantalla de inicio con controles de reproducción.
- **Compartir**: enlaces `https://acaplayer.info/s/<id>` para canciones y listas que abren la app directamente.
- **Android Auto**: biblioteca y cola desde el coche.
- **Ajustes**: tema claro/oscuro, color de acento, tipografía y texto grande; «Invítame un café» vía Play Billing.

## Estructura del repo

```
idcmusic/            La app Flutter
  lib/model/         Catálogo, índices, favoritas, descargas, listas, historial, mensaje del día
  lib/player/        Motor de audio (just_audio), sesión multimedia, Android Auto
  lib/service/       Notificaciones, enlaces profundos, respaldo, puente del widget
  lib/ui/            Páginas y widgets
  android/           Proyecto Android (widget de inicio, canales nativos)
  test/              Tests por dominio: model, player, service, widgets, network, utils
docs/                Marca, notas de modernización y pendientes de Play (sin versionar)
```

## Flujo de trabajo

- Las features salen de `develop` en ramas `feat/<slug>` y vuelven por PR a `develop`. `main` solo recibe PRs de release con tag `vX.Y.Z`.
- Verificación acotada al dominio tocado: los tests de esa carpeta más `fvm flutter analyze --no-pub`.
- Textos de interfaz, comentarios, commits y documentación en español.
- El contrato del backend (`webservice.php`) es externo: la app se adapta a lo que devuelve.

### Release

```sh
cd idcmusic
fvm flutter build appbundle --release   # para Play (requiere cmdline-tools)
fvm flutter build apk --release         # para instalar con adb
```

La firma usa el keystore configurado localmente en `android/key.properties` (no versionado).

### Mock del backend

Para desarrollar sin tocar el servidor real, la app acepta la base de la API por `--dart-define`:

```sh
fvm flutter run --dart-define=API_BASE=http://10.0.2.2:8787
```

<!-- nybo:managed:start:stack-summary -->
## Stack

Flutter + SharedPreferences + archivos JSON en documentos de la app + ninguna auth
<!-- nybo:managed:end:stack-summary -->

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

## Historial

El historial completo de versiones, desde la 0.1.0 de 2019 hasta hoy, está en [idcmusic/CHANGELOG.md](idcmusic/CHANGELOG.md). Las notas en inglés de las versiones 0.1.0 a 3.4.1 que antes vivían en este archivo quedan en el historial de git.
