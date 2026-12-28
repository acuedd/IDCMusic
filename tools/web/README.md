# Versión web

Acaplayer en el navegador, pensada para `https://acaplayer.info/app/`.

## Compilar

```bash
tools/web/build.sh          # base /app/
tools/web/build.sh /otra/   # otra carpeta del dominio
```

El resultado queda en `idcmusic/build/web`.

## Probar en local

```bash
python3 tools/mock-backend/server.py 8787
cd idcmusic
fvm flutter run -d chrome --dart-define=API_BASE=http://localhost:8787
```

El mock responde con cabeceras CORS; `acaplayer.info` no, así que desde
`localhost` no se puede usar la API real.

## Publicar

1. Sube el contenido de `idcmusic/build/web/` (no la carpeta) a `app/` en el dominio.
2. Sirve `index.html`, `flutter_bootstrap.js`, `flutter_service_worker.js` y
   `main.dart.js` sin caché larga (`Cache-Control: no-cache`): si no, tras
   actualizar seguiría abriéndose la versión anterior.
3. Abre `https://acaplayer.info/app/` y comprueba que carga el catálogo.

La app llama a la API en el mismo origen que sirve la página, con o sin `www`.
Las rutas llevan `#`, así que el servidor no necesita reglas de reescritura.
Favoritas, listas, historial y la copia del catálogo se guardan en el navegador.
