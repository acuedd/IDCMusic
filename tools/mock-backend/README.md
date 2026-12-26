# Mock del backend

Servidor Python **sin dependencias** (`http.server`) que implementa el contrato de `webservice.php` y sirve audio y una carátula de prueba. Sirve para desarrollar y probar la app sin tocar el servidor real ni depender de la red.

## Arrancar

```sh
python3 tools/mock-backend/server.py            # puerto 8787 por defecto
python3 tools/mock-backend/server.py 9000       # otro puerto
```

Y la app, desde `idcmusic/`:

```sh
fvm flutter run --dart-define=API_BASE=http://10.0.2.2:8787    # emulador Android (10.0.2.2 = host)
fvm flutter run --dart-define=API_BASE=http://127.0.0.1:8787   # simulador iOS
fvm flutter run --dart-define=API_BASE=http://<ip-del-mac>:8787  # dispositivo físico en la misma wifi
```

El servidor escucha en `0.0.0.0`, así que un teléfono en la misma red llega con la IP del equipo. Cada petición se registra en stderr con hora y parámetros.

## Qué contiene

| Archivo | Para qué |
|---|---|
| `server.py` | El servidor. Lee las operaciones (`o=<uuid>`) de `idcmusic/lib/utils/url.dart` al arrancar; si no lo encuentra, infiere la operación por los filtros recibidos. |
| `gen_test_audio.py` | Genera las pistas sintéticas de `media/test_*.m4a` (ver abajo). |
| `media/` | Dos MP3 cortos, tres pistas sintéticas y `cover.png`. |

## Datos de prueba

| Caso | Dónde |
|---|---|
| Álbum con canciones y letra | «Himnos Vol. 1» (ids 101, 102; la 101 tiene anotación con letra) |
| Canción sin carátula | «Alabaré» (201) |
| Canción cuyo audio da 404 | «Pista rota (404)» (202) y «Prueba rota (404)» (905) |
| Álbum vacío | «Álbum vacío» (id 3) |
| Artista sin imagen ni biografía | «Invitados» |
| Pistas de sincronía | Álbum «Pistas de prueba» (901–903), también al inicio de «Para ti» |

Operaciones respondidas: colecciones, autores, canciones (con filtros `idCollection`, `id_author`, `nameAuthor`, `titleResource`, `recently`), anotaciones, versión de la app (devuelve la misma que manda la app, así no sale el diálogo de actualización) y las antiguas de login/favoritos por compatibilidad. `random_sort`, `limit_from` y `limit_to` se aplican como en el backend real.

## Forzar fallos

Añade `__fail=<modo>` a cualquier petición (por ejemplo cambiando temporalmente `API_BASE` a `http://10.0.2.2:8787/?__fail=500`, o desde un test de red):

| Modo | Respuesta |
|---|---|
| `500` | HTTP 500 con cuerpo de texto |
| `html` | HTTP 200 con una página HTML (como cuando el hosting intercepta) |
| `invalid` | HTTP 200 con `{"valido":0,"razon":...}` |
| `slow` | Espera 20 s antes de responder (para probar tiempos de espera) |

## Pistas de prueba de sincronía

```sh
python3 tools/mock-backend/gen_test_audio.py
```

Genera `media/test_<seg>s_<hz>hz.wav` (y `.m4a` si existe `afconvert`, es decir, en macOS): tres pistas de 20, 45 y 90 s, cada una con un tono base distinto (220, 330 y 440 Hz) y un **tic cada segundo**, doble en 10, 20, 30… Sirven para comprobar de oído que el contador, la pausa, el seek, la velocidad y el cambio de pista coinciden con lo que suena, y para probar el mezclador del modo ensayo con varias voces sincronizadas.
