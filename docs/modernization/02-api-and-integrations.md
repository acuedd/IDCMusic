# 02 — APIs, endpoints e integraciones

> Inventario exhaustivo de todo lo que la app consume: backend propio, recursos multimedia, servicios de terceros y enlaces externos. Rutas relativas a `IDCMusic/idcmusic/`. Clasificación: **[Código]**, **[Ejecución]**, **[Inferido]**, **[No verificable]**.
>
> Los identificadores de operación del backend (parámetro `o`) se redactan como `[REDACTED-UUID]`; están en `lib/utils/url.dart:39-40`. No son credenciales, pero tampoco aportan al documento.

---

## 2.1 Inventario de servicios

| ID | Servicio | Tipo | Dominio / Base URL | Ambiente | Evidencia | Estado verificado (2026-12-22) |
|---|---|---|---|---|---|---|
| FT-SVC-001 | Backend de catálogo (PHP) | API propia, un único endpoint multi-operación | `https://idcrom.homelandplanet.com` + `/webservice.php` | Solo "release"; `Url.debug = ""` nunca se usa (`isDebug=false`, `url.dart:8,25`) | `url.dart:9,58` | **No alcanzable** con TLS válido: el certificado es de `acp.org.gt` (SAN: `acp.org.gt`, `mail.acp.org.gt`, `www.acp.org.gt`, Let's Encrypt, válido 2026-12-11→2027-03-11). Ignorando TLS, todas las rutas devuelven HTTP 200 con una página HTML "One moment, please…" (interstitial anti-bot con auto-reload). DNS resuelve a 64.239.18.131. [Ejecución] |
| FT-SVC-002 | Medios (audio e imágenes) | Archivos estáticos servidos por el mismo host | `{base}/{path}` y `{base}/{path_image}` | — | `songs_model.dart:47,53`, `collections_model.dart:45` | No verificable (depende de FT-SVC-001) |
| FT-SVC-003 | Changelog | GitHub raw | `https://raw.githubusercontent.com/acuedd/chuchofChrist/master/CHANGELOG.md` | — | `url.dart:13` | **HTTP 200**, 3 060 bytes [Ejecución] |
| FT-SVC-004 | Comprobación de conectividad | DNS | `google.com` (`InternetAddress.lookup`) | — | `url.dart:54` | — |
| FT-SVC-005 | Imagen placeholder remota | Estático | `{base}/var/configuration/theme/geniusAdminLTE/images/9792b824….png` | — | `functions.dart:63` | No alcanzable (mismo host) |
| FT-SVC-006 | Imágenes de terceros en código muerto | Estático | `i.scdn.co` (Spotify CDN), `c1.staticflickr.com` | — | `playerScreen.dart:7,9,11` | Código muerto; no usar |
| FT-EXT-001 | Google Play (app) | Enlace | `play.google.com/store/apps/details?id=gt.com.acuedd.church_of_christ` | — | `url.dart:17` | **Inconsistente**: el applicationId real es `gt.com.acuedd.idcmusic` |
| FT-EXT-002 | App Store (app) | Enlace | `apps.apple.com/gt/app/idc-romanos-16-16/id1482988461` | — | `url.dart:18` | No verificado |
| FT-EXT-003 | Play Store (desarrollador) | Enlace | `play.google.com/store/apps/developer?id=acuedd` | — | `url.dart:14` | — |
| FT-EXT-004 | App Store (desarrollador) | Enlace | `apps.apple.com/gt/developer/…/id1482988460` | — | `url.dart:15` | — |
| FT-EXT-005 | WhatsApp | Deep link web | `api.whatsapp.com/send?phone=…&text=…` | — | `url.dart:16` | Contiene un número personal (no se reproduce aquí) |
| FT-EXT-006 | Correo | `FlutterMailer` (intent/`MFMailCompose`) | dirección en `url.dart:22` | — | `about.dart:121-143` | Dato personal hardcodeado |
| FT-EXT-007 | Navegador | `flutter_web_browser` | — | — | `about.dart`, `changelog.dart:60` | — |
| FT-EXT-008 | Notificación multimedia del SO | SDK (`assets_audio_player`) | — | — | `AudioPlayerBloc.dart:121` | No verificable |

**No encontrados** [Código]: servicios de autenticación (OAuth, Firebase Auth), almacenamiento en nube, CDN dedicada, streaming adaptativo (HLS/DASH), analítica, crash reporting, notificaciones push, publicidad, WebSockets, GraphQL, clientes generados.

---

## 2.2 Catálogo de endpoints

### 2.2.1 Tabla resumen

| ID | Nombre funcional | Método | Base URL | Ruta | Auth | Consumido por | Estado |
|---|---|---|---|---|---|---|---|
| FT-EP-001 | Listar canciones (`songs`) | POST (form-urlencoded) | `https://idcrom.homelandplanet.com` | `/webservice.php` | Ninguna efectiva (token opcional, bug) | FT-SCR-004, FT-SCR-006, FT-SCR-007 | En uso; **no verificable** |
| FT-EP-002 | Listar colecciones (`collections`) | POST (form-urlencoded) | ídem | `/webservice.php` | Ninguna efectiva | FT-SCR-004, FT-SCR-005 | En uso; **no verificable** |
| FT-EP-003 | Archivo de audio | GET (streaming progresivo por la librería) | ídem | `/{path}` | Ninguna | FT-SCR-007 | En uso; no verificable |
| FT-EP-004 | Changelog | GET | `https://raw.githubusercontent.com` | `/acuedd/chuchofChrist/master/CHANGELOG.md` | Ninguna | FT-SCR-012 | En uso; **200 OK** |
| FT-EP-005 | Imagen de portada | GET | `https://idcrom.homelandplanet.com` | `/{path_image}` | Ninguna | FT-SCR-004/005/006/007 | En uso; no verificable |

### 2.2.2 Protocolo común del backend (`Connection.con`)

Evidencia: `lib/utils/url.dart:37-79`. **[Código]**

| Elemento | Valor |
|---|---|
| Cliente | `package:http` (`http.post`) |
| Content-Type | `application/x-www-form-urlencoded` (por defecto de `http.post` con `body: Map`) |
| Headers personalizados | Ninguno |
| Parámetros base | `o` = UUID de operación (`songs` o `collections`), `f` = `"json"`, `m` = `"am"` |
| Parámetros opcionales | Se fusionan desde el repositorio (ver fichas) |
| Timeout | 30 s (`url.dart:58`) |
| Pre-chequeo | `InternetAddress.lookup("google.com")` antes de cada POST |
| Decodificación | `jsonDecode(utf8.decode(res.bodyBytes))` → `Map<String, dynamic>` |
| Respuesta no 200 | `{"valido": 0}` |
| Sin red | `{"interneet": "no"}` |
| Timeout | `{"timeout": "exceeded"}` |
| Otro error | Devuelve el objeto `Exception` (no un Map) |
| Reintentos | Ninguno |
| Caché | Ninguna |
| Cancelación | Ninguna |

La UI interpreta `valido` (1 = éxito) y `razon` (mensaje de error) en `principal_screen.dart:185-188`. **[Código]**

### 2.2.3 Fichas por endpoint

#### FT-EP-001 — Listar canciones

| Campo | Valor |
|---|---|
| Objetivo | Obtener canciones activas, opcionalmente filtradas por autor, tag, colección o título |
| Archivo / función | `lib/bloc/repository/idc_api.dart:16-45` `IDCRepository.fetchSongs` |
| Método / ruta | POST `/webservice.php` |
| Body (form) | `o=[REDACTED-UUID]`, `f=json`, `m=am`, `active=Y` (siempre), opcionales: `t` (token, **solo si está vacío**, `idc_api.dart:24`), `nameAuthor`, `nameTag`, `nameCollection`, `idCollection`, `titleResource` |
| Parámetros aceptados pero ignorados | `lessTime`, `olderTime`, `active` (sobrescrito) |
| Response body (reconstrucción inferida desde `songs_model.dart:11,16-56` y `principal_screen.dart:185-188`) | ver JSON abajo |
| Códigos conocidos | 200 (único tratado). Cualquier otro → `{"valido":0}` |
| Modelos | `SongModel`, `Song`, `Tag` |
| Consumidores | `IDCBloc.FetchFirstPagePlayer` y `FetchSongs` (Home), `SongAlbumBloc.FetchSongByAlbum` (Álbum, `idCollection`), `MyAudioPlayerRepository.getAll` (Reproductor; `idCollection:"0"` en `player_page.dart:70,76`, que el repositorio ignora y llama `fetchSongs()` sin filtro) |
| Reutilización | **Adaptable** si el backend vuelve a estar disponible: el contrato es simple. Requiere un wrapper REST/BFF para tipado, paginación y HTTPS válido |

```json
// FT-EP-001 — respuesta RECONSTRUIDA (inferida del parser; no observada)
{
  "valido": 1,
  "razon": "",
  "resources": [
    {
      "id_resource": 123,
      "title_resource": "Nombre del coro",
      "fullname": "Nombre del autor o grupo",
      "id_collection": 7,
      "name_collection": "Nombre del álbum",
      "path": "uploads/audio/archivo.mp3",
      "path_image": "uploads/images/portada.jpg",
      "duration": "03:45",
      "sourcetype": "mp3",
      "active": "Y",
      "tags": [ { "id_tag": 1, "name_tag": "adoración" } ]
    }
  ]
}
```

Notas: los tipos de `id_*`, `duration` y `active` son `dynamic` en el cliente, así que pueden ser string o número. `path` y `path_image` se concatenan a la base URL (`songs_model.dart:47,53`), lo que indica rutas relativas.

#### FT-EP-002 — Listar colecciones (álbumes)

| Campo | Valor |
|---|---|
| Objetivo | Obtener colecciones (álbumes) con autor, fecha y portada |
| Archivo / función | `idc_api.dart:47-73` `IDCRepository.fetchCollections` |
| Método / ruta | POST `/webservice.php` |
| Body (form) | `o=[REDACTED-UUID]`, `f=json`, `m=am`, opcionales: `t` (si no vacío, `idc_api.dart:54`), `nameAuthor`, `releaseDate`, `lowerReleaseDate`, `nameCollection` |
| Response | `detailCollections[]` (`CollectionModel.fromJson`, `collections_model.dart:12`) o `resources[]` (`fromJsonCollection`, `:18`); el código vivo usa `detailCollections` (`principal_screen.dart`, `collections_carousel.dart`) |
| Modelos | `CollectionModel`, `Collection` |
| Consumidores | `IDCBloc.FetchFirstPagePlayer` (Home), `AlbumBloc.FetchCollections` (Todos los álbumes) |
| Reutilización | Adaptable (igual que FT-EP-001) |

```json
// FT-EP-002 — respuesta RECONSTRUIDA (inferida)
{
  "valido": 1,
  "detailCollections": [
    {
      "id": 7,
      "name_collection": "Nombre del álbum",
      "release_date": "2020-05-01",
      "id_Autor": 3,
      "fullname": "Nombre del autor o grupo",
      "path_image": "uploads/images/portada.jpg"
    }
  ]
}
```

#### FT-EP-003 — Archivo de audio

| Campo | Valor |
|---|---|
| Objetivo | Streaming progresivo de la pista |
| Construcción | `'${Url.getURL()}/${json["path"]}'` (`songs_model.dart:47`) → `Audio.network(song.path)` (`functions.dart:166`) |
| Auth / headers | Ninguno; URL pública permanente (no hay URLs firmadas ni temporales) |
| Formato | Desconocido; `sourcetype` sugiere `mp3`. [Inferido] |
| Reutilización | Requiere decidir: CDN + URLs firmadas vs. público (ver 09 FT-Q-006) |

#### FT-EP-004 — Changelog

| Campo | Valor |
|---|---|
| Archivo / función | `idc_api.dart:11-14` → `Connection.fetchData` (`url.dart:82-87`, `Dio().get`, nueva instancia por llamada, sin timeout) |
| Response | Markdown crudo (text/plain) renderizado con `flutter_markdown` |
| Estado | 200 OK el 2026-12-22. El contenido corresponde a la app de eventos de 2019, no a IDC Music |
| Reutilización | Patrón válido (changelog remoto) pero debe apuntar al repo nuevo o eliminarse |

#### FT-EP-005 — Imagen de portada

Construida igual que FT-EP-003 con `path_image`; se carga con `CachedNetworkImageProvider` (`functions.dart:22`, `album_page.dart:81`). Sin tamaños/variantes. **[Código]**

---

## 2.3 Contratos y dependencias

| Aspecto | Hallazgo | Evidencia |
|---|---|---|
| Dependencias entre endpoints | Home llama FT-EP-001 y luego FT-EP-002 **secuencialmente**; ninguna depende de la otra (podrían ir en paralelo) | `idc_bloc.dart:41-51` |
| Orden de ejecución | Splash no precarga. Primera red al construir Home | `principal_screen.dart:130` |
| Paginación | **Inexistente**: FT-EP-001 devuelve todas las canciones activas | `idc_api.dart:43` |
| Filtros | Soportados por el backend (`nameAuthor`, `nameTag`, `nameCollection`, `idCollection`, `titleResource`) pero la UI solo usa `idCollection` | `idc_api.dart:27-41` |
| Ordenamiento | Sin parámetros de orden | — |
| Tokens / sesión | `t` opcional; nunca se obtiene. Sin renovación ni expiración | `idc_api.dart:21-26` |
| Reintentos | Ninguno | `url.dart` |
| Timeouts | 30 s en POST; ninguno en Dio GET | `url.dart:58,84` |
| Caché | Ninguna de datos; imágenes vía `cached_network_image` | — |
| Sincronización | No aplica (sin datos de usuario) | — |
| Consumo innecesario | (a) DNS a google.com en cada POST; (b) `getAll()` → FT-EP-001 completa en cada play/pause/stop; (c) PlayerPage vuelve a pedir toda la lista aunque Home ya la tenía; (d) AlbumPage pide la lista por `idCollection` y además no la muestra | `url.dart:54`, `AudioPlayerBloc.dart:83,94,105`, `player_page.dart:70,76` |
| Solicitudes duplicadas | Sí: la misma lista de canciones se descarga en Home, en PlayerPage y en cada cambio de estado del reproductor | ídem |

### Diagrama de secuencia: carga de Home

```mermaid
sequenceDiagram
  participant H as Home
  participant B as IDCBloc
  participant R as IDCRepository
  participant P as SharedPreferences
  participant C as Connection
  participant D as DNS google.com
  participant W as webservice.php
  H->>B: FetchFirstPagePlayer
  B-->>H: RequestLoading
  B->>R: fetchSongs()
  R->>P: get token_user (null)
  R->>C: con("songs", {active:Y})
  C->>D: lookup
  D-->>C: ok
  C->>W: POST o,f,m,active
  W-->>C: 200 JSON
  C-->>R: Map
  R-->>B: Map songs
  B->>R: fetchCollections()
  R->>P: get token_user
  R->>C: con("collections", {})
  C->>D: lookup
  C->>W: POST o,f,m
  W-->>C: 200 JSON
  C-->>B: Map collections
  B-->>H: RequestLoadedDual
```

### Diagrama de secuencia: reproducir (con las peticiones redundantes)

```mermaid
sequenceDiagram
  participant P as PlayerPage
  participant AB as AudioPlayerBloc
  participant AR as MyAudioPlayerRepository
  participant R as IDCRepository
  participant W as webservice.php
  participant AAP as AssetsAudioPlayer
  P->>AB: InitializeAudio("0")
  AB->>AR: getAll(idCollection:"0")
  AR->>R: fetchSongs() ignorando idCollection
  R->>W: POST songs
  W-->>AR: lista completa
  AB-->>P: AudioPlayerReady
  P->>AB: TriggeredPlayAudio(model)
  AB->>AAP: open(Audio.network(path))
  AAP->>W: GET /{path} (stream)
  AAP-->>AB: playerState.play
  AB->>AR: getAll() de nuevo
  AR->>W: POST songs
  AB-->>P: AudioPlayerPlaying
```

---

## 2.4 Viabilidad de reutilización del backend

### 2.4.1 Estado verificado

| Prueba (2026-12-22, solo lectura) | Resultado | Clasificación |
|---|---|---|
| `curl https://idcrom.homelandplanet.com/` | Fallo TLS: certificado emitido para `acp.org.gt` | [Ejecución] |
| `openssl s_client` | Subject `CN=acp.org.gt`, SAN sin `idcrom.homelandplanet.com` | [Ejecución] |
| `curl -k` GET `/`, GET `/webservice.php`, POST `songs`, POST `collections` | HTTP 200 **HTML** "One moment, please…" (12 KB, interstitial con `window.location.reload()` a 5 s). Ningún JSON | [Ejecución] |
| `curl http://` (texto claro) | HTTP 200, sin redirección a HTTPS | [Ejecución] |
| Changelog GitHub raw | HTTP 200, 3 060 bytes | [Ejecución] |

**Conclusión:** el backend **existe en DNS y responde**, pero (a) no tiene certificado válido para su hostname, por lo que `package:http` en Dart y cualquier cliente moderno rechazan la conexión, y (b) está detrás de un desafío anti-bot que un cliente móvil no puede resolver. Hoy la app no podría cargar el catálogo. No se pudo observar ningún contrato real. **[Ejecución]**

### 2.4.2 Decisión por endpoint

| Endpoint | Decisión | Justificación |
|---|---|---|
| FT-EP-001 songs | **Adaptar** (si el backend se recupera) o **Reemplazar** | Contrato plano y sin paginación; parámetros de filtro útiles. Necesita HTTPS válido, JSON tipado y paginación |
| FT-EP-002 collections | Adaptar o Reemplazar | ídem |
| FT-EP-003 audio | Reemplazar por CDN / object storage con URLs firmadas o públicas según FT-Q-006 | Sin control de acceso, sin rangos verificados, mismo host que el PHP |
| FT-EP-004 changelog | Eliminar del MVP | Contenido de otra app; una app de música no necesita changelog remoto |
| FT-EP-005 imágenes | Reemplazar por CDN con variantes de tamaño | Portadas en varios tamaños (lista, detalle, notificación) |

### 2.4.3 Nuevas capacidades que requieren endpoints inexistentes

| Capacidad (doc 03/07) | Endpoint necesario | Observación |
|---|---|---|
| Búsqueda | `GET /search?q=&type=` (o filtros de FT-EP-001) | El backend actual acepta `titleResource`, `nameAuthor`, `nameTag`; podría bastar en un primer paso |
| Artistas | `GET /artists`, `GET /artists/{id}` | La entidad existe implícita (`id_Autor`, `fullname`) |
| Géneros / tags | `GET /tags`, filtro `tag` | `tags[]` existe en canciones |
| Favoritos, playlists, historial | CRUD autenticado | Requiere identidad de usuario (FT-Q-009) |
| Nuevos lanzamientos | `GET /collections?sort=release_date` | `release_date` existe |
| Letras | `GET /songs/{id}/lyrics` | Sin datos hoy |
| Descargas | URLs firmadas o licencia offline | Decisión de derechos (FT-Q-007) |

### 2.4.4 Recomendación

1. **No reutilizar el backend tal cual.** Aunque vuelva a servir JSON, su contrato (un `webservice.php` multi-operación con UUIDs, form-urlencoded, sin versión, sin paginación, sin TLS correcto) no es una base sana para una app nueva.
2. **Incorporar un BFF** (Backend for Frontend) en NestJS, aprovechando la experiencia del equipo (ver 05 §5.3), que:
   - exponga una API REST versionada (`/v1`) con OpenAPI, desde la que se genera el cliente móvil;
   - en una primera fase haga de **adaptador** del `webservice.php` si este se restablece, mapeando `resources`/`detailCollections` a entidades `Song`, `Album`, `Artist`, `Tag`;
   - en fase posterior sea el backend definitivo con su propia base de datos y almacenamiento de medios.
3. **Sí se requiere una nueva versión de la API** (v1 del BFF). La compatibilidad con la app Flutter antigua no es un requisito: no está publicada en un estado funcional verificable.
4. **Acción inmediata (Fase 0):** confirmar con el propietario del hosting si `idcrom.homelandplanet.com` sigue siendo el servidor del catálogo, obtener un volcado de la base de datos o del directorio de medios, y capturar respuestas reales para fijar el contrato. Ver 09 FT-Q-005.
