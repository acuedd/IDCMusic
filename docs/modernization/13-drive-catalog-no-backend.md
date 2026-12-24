# 13. Catálogo desde Google Drive sin backend y retiro del login con Google

Fecha: 2026-12-23. Base: rama `feature/mini-player` en `9ebd0bd`, versión 3.6.0+47,
app "Acaplayer" (`IDCMusic/idcmusic`). Complementa a [12](12-develop-inventory-and-port-plan.md).

Objetivo: que la app deje de depender de `https://acaplayer.info/webservice.php` y lea el
catálogo de canciones desde la carpeta pública de Drive
`https://drive.google.com/drive/folders/1z_jCjLuneHec_IWEdmgDMys4dBfIHET4`
("Acapella Music App Library"), y quitar el login con Google, que ya no se usará.

## 1. Cómo consume datos la app hoy

| Pieza | Dónde | Qué hace |
|-------|-------|----------|
| Base URL y cliente | `lib/utils/url.dart:8-13` (`https://acaplayer.info`, override `--dart-define=API_BASE`), `Connection` en `url.dart:82-141` (dio, timeout 45 s) | Un solo endpoint físico: `POST {base}/webservice.php?o=<op>&f=json&m=am` |
| Operaciones | `url.dart:83-93` | `songs`, `authors`, `collections`, `registerUser`, `versionApp`, `login`, `login_uid`, `checkUpDateFavoriteList`, `saveFavoriteList` (stub, no llama), `getAnnotations` |
| Repositorio | `lib/service/base_repository.dart` | `fetchShongList` (filtros `idCollection`, `idAuthor`, `titleResource`, `recently`, `limit_from/to`, `random_sort`, `t`, `allowhidden`; devuelve `resources`), `fetchAuthors` (`detailAuthors`), `fetchCollections` (`detailCollections`), `fetchChangelog` (GET a GitHub raw, no es webservice) |
| Agregador de Inicio | `lib/model/home_model.dart:13-55` | 4 llamadas en paralelo: colecciones, autores, canciones, recientes |
| Listas | `lib/model/song_model.dart:14-47` (`AlbumListModel`, `AuthorsListModel`, `SongListModel`), `collections_model.dart`, `artist_model.dart` | Todas pasan por `BaseRepository` |
| Mapeo de respuesta | `lib/utils/functions.dart:~250-260` | `id_resource` → `songid`, `title_resource` → `title`, ruta → `url`, imagen → `pic` |
| Modelo canción | `lib/model/song_model.dart:497-574` (`Song`) | `songid`, `title`, `author`, `lrc` (sin uso en UI), `url`, `pic`, `ext`, `annotation1/2`, `name_collection`, `sourcetype`, `tags` |
| Modelo álbum | `lib/model/collections_model.dart:16-62` | `id`, `name_collection`, `release_date`, `id_Autor`, `path_image` (vía `Url.media`), `fullname` |
| Modelo artista | `lib/model/artist_model.dart:16-63` | `id`, `nickname`, `fullname`, `firstname`, `lastname`, `path_image`, `biography_author` |
| Reproductor | `lib/player/just_audio_engine.dart:110-122` | Archivo local si está descargado, si no `AudioSource.uri(s.url)` (streaming). Portada `artUri = s.pic` o fallback |
| Descargas | `lib/model/download_model.dart:71-95, 105` | `http.readBytes(s.url)` → `documentsDirectory/<songid>` sin extensión; lista `Song.toJson` en `kDownloadList` |
| Local sin servidor | `favorite_model.dart`, `playlists_model.dart`, `download_model.dart`, `search_model.dart` | Favoritos, playlists, descargas e historial ya son 100 % locales |

Conclusión: el punto de cambio único es `BaseRepository` + `Connection`. Si el nuevo origen
devuelve las mismas tres listas (`resources`, `detailAuthors`, `detailCollections`) con las
mismas claves, la UI y el mapeo de `functions.dart` no cambian.

## 2. Qué depende del login con Google

| Pieza | Dónde | Notas |
|-------|-------|-------|
| Autenticación | `lib/service/authenticate.dart` (`Authentication`, 18-150) | `signInWithGoogle` → Firebase credential → `registerUser` → `login` → `tokenGenius` en SharedPreferences. `available=false` si no hay Firebase |
| Provider | `lib/main.dart:80` | `Authentication.instance()` registrado como provider |
| UI | `lib/ui/page/tab/favorite_page.dart:60,86-94`, `lib/ui/page/user_library.dart` | Favoritos muestra `UserLibrary` según sesión; botón "Login con Google" (`user_library.dart:145`); `syncSongsPerUser` usa `checkUpDateFavoriteList` y `saveFavoriteList` (stub) |
| Parámetros de API | `base_repository.dart:16-22` | `t` (token) y `allowhidden = userloged` en `songs`/`authors`/`collections` |
| Dependencias | `pubspec.yaml:30-33` | `firebase_core`, `firebase_messaging`, `firebase_auth`, `google_sign_in` |
| Config nativa | `android/app/build.gradle.kts:12-15` (aplica `google-services` solo si existe `google-services.json`, que NO está en el repo), `ios/Runner/GoogleService-Info.plist` (sí está) | |
| Push | `lib/service/push_notificacions_service.dart`, `main.dart:44-46, 64-66` | FCM, topics `new_releases` y por plataforma. Sin backend nadie publica en el topic |

No hay guard de rutas. Sin sesión la app funciona igual; el login solo cambia la pantalla de
Favoritos y añade `t`/`allowhidden` a las consultas. Quitarlo no pierde funcionalidad.

## 3. Qué hay en la carpeta de Drive (verificado 2026-12-23)

Pruebas hechas con curl, sin cuenta de Google:

| Prueba | Resultado |
|--------|-----------|
| Listado anónimo `https://drive.google.com/embeddedfolderview?id=<folder>#list` | OK. HTML con `id="entry-<fileId>"`, `flip-entry-title`, fecha de modificación |
| Descarga `https://drive.google.com/uc?export=download&id=<fileId>` | 303 → `https://drive.usercontent.google.com/download?id=<id>&export=download` → 200 `audio/mpeg` / `audio/mp4` / `image/jpeg`, `content-disposition` con nombre real |
| Range `bytes=1000-1999` sobre esa URL | 206, `accept-ranges: bytes` (el seek del reproductor funciona) |
| Miniatura `https://drive.google.com/thumbnail?id=<fileId>&sz=w600` | 302 → 200 `image/jpeg` |
| API oficial `https://www.googleapis.com/drive/v3/files?q='<folder>'+in+parents` sin key | 403 `PERMISSION_DENIED`. Requiere API key de un proyecto de Google Cloud |

Estructura real (18 carpetas de artista en la raíz, sin archivos sueltos):

| Artista (carpeta) | Id | Forma |
|-------------------|----|-------|
| Acapella | `11saEYJnj3-Z-fBL0EZZasf4z_Q9fig5k` | Subcarpetas de álbum: "ABV", "Acapella en español" (10 mp3 "01 Título.mp3", 2016) |
| Coro Jeshua Zoe | `1Y3x4vxl1sPKCyTACLZepuFkjFdkQskj6` | Álbumes "Herencia Espiritual_Coro_Jeshua_Zoe_…", "Sin Reservas_…"; pistas "10_Cerca de ti.m4a"; portada `HERENCIA_ESPIRITUAL_CJZ_IC` sin extensión (Drive la sirve como jpg) |
| En su nombre | `1co4rhAlFLOV02T06PlQa4LrtXiao5_1c` | no inspeccionado |
| Enviados de Dios | `1ibsm1LGQH4m8b47mhDo8ET7ThX0jI_e6` | no inspeccionado |
| Grupo vocal Peniel | `1r3JDC_My_Tn2JSAq0owKyUuettzYL_zX` | 18 mp3 sueltos, sin número de pista, nombre con artista repetido |
| Koinonia | `1FivxeG7P2jnMhI37Bury0xl-K3-qyG4W` | no inspeccionado |
| Masterin con fe | `1bRtHqsJqvkRFzdixtP3Ca6uAbNh1LDK3` | 1 mp3 suelto |
| Melodías del corazón | `1jxb7fcUh0ODyo-j_7kl_u2rz8NcEt0pP` | no inspeccionado |
| Ministerio PROSKUNEO | `1dEG2IxEEHCZGX9vAvVzwziYngnLwgLzB` | no inspeccionado |
| Nota | `1b-GM6OXbYFQcCtvNW-MUagAQ8hRgpu7-` | no inspeccionado |
| Praise & Harmony(acapella company) | `18agrVjOqfg9sD7rdjyBwYcW8ZY_sMuYf` | no inspeccionado |
| Regocijo acapella | `1FMLOPjscnVL8qucCBavqPLfeAhGXC_vU` | no inspeccionado |
| Richard Girón | `1EffboqvbaMcihWiXHdApyZvCWL9Hbjcu` | no inspeccionado |
| Sarchi Studio | `1A3DLOmfK4o--ZnOfW6LDVUqI-pPNeDZ3` | no inspeccionado |
| Tes A.T | `1DWLEEAq-kSIVaU4P1f2KZJdVO5ks7Z3-` | no inspeccionado |
| The Rubios Music | `1ciyH5jmLiS-xFITZgV9OsLfCifqb40ra` | no inspeccionado |
| Voces de la Iglesia | `1bKBNWFC2I6Qkx5vms_CVUdKMfXJ6yoPd` | no inspeccionado |
| Voces Music | `1mh-aYCmmH3r5uomOAX6WkxzrWQOir3g6` | no inspeccionado |

Hallazgos que condicionan el diseño:

- Dos formas mezcladas: artista → álbum → pistas, y artista → pistas sueltas.
- Formatos mp3 y m4a. El reproductor (just_audio) soporta ambos.
- Numeración inconsistente: `10_Título`, `01 Título`, o sin número.
- Portadas a veces sin extensión. No hay portada de artista.
- No hay letras, duración, año de lanzamiento ni biografías en ningún sitio.
- Nombres de carpeta largos con guiones bajos (`Herencia Espiritual_Coro_Jeshua_Zoe_Iglesia_de_Cristo_El_Salvador`).

## 4. Opciones evaluadas

| Opción | Pros | Contras | Veredicto |
|--------|------|---------|-----------|
| A. La app lee Drive en vivo (scraping de `embeddedfolderview`) | Sin servidor, sin clave | 3 niveles de peticiones por arranque; HTML no oficial que Google puede cambiar; sin duración, orden ni letras; búsqueda global imposible sin recorrer todo | Descartada como fuente principal |
| B. La app lee Drive en vivo con API key v3 | Datos estables (mimeType, fecha, thumbnail) | Clave embebida en el APK (restringible a Android/iOS, pero visible); mismas 3 rondas de peticiones; cuota de API; sin metadatos de música | Descartada como principal; válida como respaldo |
| C. Catálogo estático `catalog.json` generado por script + audio/portadas desde Drive | Un solo GET al arrancar, filtros en memoria, metadatos enriquecibles (duración, letras, año), URL de audio recambiable sin publicar app, sin claves en la app | Hay que correr el script cuando se sube música | **Elegida** |

## 5. Arquitectura propuesta

```mermaid
flowchart LR
  Drive[(Carpeta pública Drive\nartista/álbum/pistas)] -->|lista con API key\no scraping| Script[tools/drive-catalog/build_catalog.py]
  Script -->|genera| JSON[catalog.json]
  JSON -->|commit / upload| Host[GitHub raw o Pages\n(o archivo en Drive)]
  App[Acaplayer] -->|GET una vez + caché| Host
  App -->|streaming / descarga\nuc?export=download&id=| Drive
```

### 5.1 Esquema de `catalog.json`

Calza con las claves que ya mapea `functions.dart`, para no tocar la UI.

```json
{
  "version": "2026-12-23T18:00:00Z",
  "generated_by": "build_catalog.py 0.1",
  "app": { "min_version": "3.6.0", "message": "" },
  "authors": [
    { "id": "<folderId>", "nickname": "Coro Jeshua Zoe", "fullname": "Coro Jeshua Zoe",
      "firstname": "", "lastname": "", "path_image": "<url>", "biography_author": "" }
  ],
  "collections": [
    { "id": "<folderId>", "name_collection": "Herencia Espiritual", "id_Autor": "<folderId>",
      "release_date": "2021-11-20", "path_image": "<url>", "fullname": "Coro Jeshua Zoe" }
  ],
  "resources": [
    { "id_resource": "<fileId>", "title_resource": "Cerca de ti", "track": 10,
      "id_author": "<folderId>", "id_collection": "<folderId>",
      "fullname": "Coro Jeshua Zoe", "name_collection": "Herencia Espiritual",
      "url": "https://drive.google.com/uc?export=download&id=<fileId>",
      "path_image": "<url>", "sourcetype": "m4a", "duration": "3:41",
      "size": 5216768, "modified": "2021-11-20", "lrc": "", "active": "Y", "tags": [] }
  ]
}
```

Reglas del generador:

- Ids: id de carpeta/archivo de Drive (estables aunque se renombre).
- Artista con archivos de audio directamente dentro → álbum virtual "Sencillos" con id
  `<artistFolderId>-singles`.
- Número de pista: regex `^(\d+)[ _.\-]+`; el título es el resto, con `_` → espacio y
  recortes de sufijos tipo `(192 kbps)` o `(mp3cut.net)`.
- Nombre de álbum: carpeta con `_` → espacio; si contiene el nombre del artista al final se
  recorta (`Herencia Espiritual_Coro_Jeshua_Zoe_…` → `Herencia Espiritual`). Se puede
  sobreescribir con `album.json`.
- Portada del álbum: primer archivo cuyo MIME sea `image/*` (con o sin extensión); si no
  hay, la del artista; si no, vacío y la app usa su fallback.
- Portada del artista: `artist.jpg` en su carpeta, o la de su primer álbum.
- `release_date`: `modifiedTime` de la carpeta (o `album.json.year`).
- Recientes: orden por `modified` descendente.
- Duración: opcional, requiere descargar cada archivo una vez (mutagen o ffprobe). Se cachea
  por `md5Checksum` para no volver a bajarlo.
- Letras: si junto a la pista hay `NN - Título.lrc` o `.txt`, su URL de descarga va en `lrc`.
- `active: "N"` para archivos listados en `hidden.txt` de la carpeta, por si hay que ocultar
  algo sin borrarlo.

### 5.2 Convenciones para nuevas subidas (sin reordenar lo existente)

```
Artista/
  artist.jpg                 (opcional)
  artist.json                (opcional: fullname, biography, country)
  Álbum/
    cover.jpg
    album.json               (opcional: name, year, description)
    01 - Título.mp3
    01 - Título.lrc          (opcional)
```

### 5.3 Generador `tools/drive-catalog/`

- `build_catalog.py`: Python 3 sin dependencias obligatorias. Dos "listers" intercambiables:
  `DriveApiLister` (API key, `files.list` con `q='<id>' in parents`, campos
  `id,name,mimeType,size,modifiedTime,md5Checksum,thumbnailLink`, paginado) y
  `EmbeddedViewLister` (scraping de `embeddedfolderview`, sin clave; el regex ya probado:
  `id="entry-([^"]+)".*?flip-entry-title">([^<]+)<.*?flip-entry-last-modified"><div>([^<]*)<`).
- `--durations` descarga audio a caché local y mide duración.
- `--validate` comprueba que cada `url` responde 200/206 con `audio/*` (muestra, no todo).
- Salida: `catalog.json` + `catalog.min.json` + reporte de anomalías (sin portada, sin
  número de pista, nombres sospechosos).
- Publicación: commit a GitHub (rama `catalog` o carpeta `catalog/` en `gh-pages`), o
  `--upload-to-drive` con un id fijo (requiere OAuth del dueño; solo para esa variante).

### 5.4 Cambios en la app

1. `lib/service/catalog_repository.dart`: carga `CATALOG_URL` (dart-define, con default a la
   URL publicada), guarda cuerpo y `version` en SharedPreferences, sirve
   `fetchShongList/fetchAuthors/fetchCollections` con la misma firma filtrando en memoria
   (idCollection, idAuthor, titleResource con búsqueda sin acentos, recently, limit, random).
   Si no hay red y hay caché, usa la caché. `BaseRepository` delega en él.
2. `lib/utils/url.dart`: eliminar `Connection.post` al webservice y las operaciones; dejar
   `fetchData` (changelog) y añadir `catalogUrl`.
3. Quitar login: borrar `authenticate.dart`, `user_library.dart`; quitar el provider en
   `main.dart:80`; `favorite_page.dart` muestra la lista local directamente; eliminar
   operaciones `registerUser`, `login`, `login_uid`, `checkUpDateFavoriteList`,
   `saveFavoriteList`, `getAnnotations` y los parámetros `t`/`allowhidden`; limpiar claves
   `userloged`, `googleUID`, `tokenGenius` de SharedPreferences en el primer arranque.
4. Anotaciones (`annotation1/2`, `getAnnotations`): sin backend no existen. Quitar el botón o
   alimentarlas desde `album.json`/`track notes` en el catálogo (decisión pendiente).
5. `versionApp`: sustituir por `app.min_version` del catálogo o eliminar el diálogo.
6. Firebase: quitar `firebase_auth` y `google_sign_in` del pubspec y
   `ios/Runner/GoogleService-Info.plist`. `firebase_core`/`firebase_messaging` según la
   decisión de push (§7).
7. Descargas: guardar con extensión según `sourcetype`; confirmar que `http.readBytes` sigue
   el 303 (lo hace por defecto en GET) y que `AudioSource.file` reproduce m4a en iOS.
8. Mock: `tools/mock-backend` pasa a servir `catalog.json` de prueba (y las URLs de media
   locales) para desarrollo sin red.
9. Tests: unitarios del parser del catálogo y de los filtros en memoria; test del regex de
   título/pista con los nombres reales listados en §3.
10. Docs: este archivo + actualización de `02-api-and-integrations.md` y README de docs.

## 6. Qué se necesita (checklist)

- [ ] Carpeta de Drive pública con "cualquiera con el enlace puede ver" (ya lo está).
- [ ] Decidir hosting de `catalog.json`: GitHub (recomendado) o Drive.
- [ ] Si se usa API key: proyecto en Google Cloud, habilitar "Google Drive API", crear API
      key restringida a esa API. Solo la usa el script, no se embebe en la app.
- [ ] Python 3 en la máquina que genera el catálogo; `mutagen` o `ffprobe` si se quieren
      duraciones.
- [ ] Portadas: subir `cover.jpg` donde falte; `artist.jpg` por artista si se quiere imagen
      en la pestaña de artistas.
- [ ] Letras: subir `.lrc`/`.txt` junto a la pista si se quieren mostrar (la UI de letras hay
      que construirla; `Song.lrc` existe pero no se usa).
- [ ] Decidir el nombre del álbum virtual para pistas sueltas ("Sencillos").
- [ ] Decidir el destino de las notificaciones push (§7).
- [ ] Decidir el destino de las anotaciones por canción (§7).

## 7. Decisiones pendientes

| Tema | Opciones | Recomendación |
|------|----------|---------------|
| Push | (a) eliminar Firebase por completo; (b) conservar `firebase_messaging` y enviar avisos a mano desde la consola de Firebase | (a) si no se van a enviar avisos; `google-services.json` ni siquiera está en el repo |
| Hosting del catálogo | GitHub raw/Pages vs archivo en Drive | GitHub: versionado, sin cuota de Drive en el camino caliente, misma técnica que el changelog |
| Lister del script | API key vs scraping | API key: datos estables; scraping como respaldo |
| Duración | con/sin descarga de audio en el script | Con, una sola vez, cacheado por md5 |
| Anotaciones | quitar / mover al catálogo | Quitar en la primera versión |
| Álbum virtual | nombre | "Sencillos" |

## 8. Riesgos

- **Cuota de Drive por archivo.** Google limita descargas por archivo y día (no documentado).
  Un archivo muy pedido puede responder "quota exceeded" 24 h. Mitigación: la caché de
  descargas ya existente; si crece el uso, mover audio a un almacenamiento estático
  (Cloudflare R2, GitHub Releases) cambiando solo el campo `url` del catálogo.
- **Endpoint no oficial.** `uc?export=download` redirige hoy a `drive.usercontent.google.com`.
  Puede cambiar. Por eso `url` vive en el catálogo y no se construye en la app: regenerar el
  JSON basta.
- **Archivos > 100 MB** muestran interstitial de antivirus en vez del binario. No aplica a
  canciones; documentarlo para evitar subir vídeos.
- **Redirecciones en el reproductor.** ExoPlayer (Android) y AVPlayer (iOS) siguen el 303.
  Verificar en dispositivo real con un m4a y un mp3 antes de cerrar la fase.
- **Nombres sucios.** El generador normaliza, pero habrá casos manuales; el reporte de
  anomalías del script es la lista de tareas de limpieza.
- **Catálogo desactualizado.** Si se sube música y no se corre el script, no aparece. Opción
  futura: GitHub Action programada que regenera el catálogo cada noche.

## 9. Fases de trabajo

| Fase | Entregable | Criterio de salida |
|------|------------|--------------------|
| F0 Generador | `tools/drive-catalog/build_catalog.py` + `catalog.json` de 3 artistas (Coro Jeshua Zoe, Acapella, Grupo vocal Peniel) | JSON válido, 200/206 en una muestra de URLs, reporte de anomalías |
| F1 Repositorio | `catalog_repository.dart` detrás de `BaseRepository`, dart-define `CATALOG_URL`, caché | Inicio, álbumes, artistas, búsqueda y recientes cargan desde el JSON; reproducción y seek OK en emulador |
| F2 Sin login/backend | Retiro de `authenticate.dart`, `user_library.dart`, operaciones y Firebase según §7 | `flutter analyze` limpio, sin referencias a `webservice.php`, Favoritos funciona en local |
| F3 Cierre | Descargas con extensión, mock actualizado, tests, docs, catálogo completo de 18 artistas | Suite verde, catálogo publicado, versión 3.7.0 |

## 10. Referencias

- Carpeta raíz: `https://drive.google.com/drive/folders/1z_jCjLuneHec_IWEdmgDMys4dBfIHET4`
- Listado embebido: `https://drive.google.com/embeddedfolderview?id=<folderId>#list`
- Descarga directa: `https://drive.google.com/uc?export=download&id=<fileId>`
- Miniatura: `https://drive.google.com/thumbnail?id=<fileId>&sz=w600`
- Drive API v3 `files.list`: `https://www.googleapis.com/drive/v3/files?q='<folderId>'+in+parents&key=<API_KEY>&fields=nextPageToken,files(id,name,mimeType,size,modifiedTime,md5Checksum,thumbnailLink)&pageSize=1000`
