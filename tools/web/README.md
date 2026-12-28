# Versión web

Acaplayer en el navegador, pensada para `https://acaplayer.info/app/`.

## Compilar

```bash
tools/web/build.sh          # base /app/
tools/web/build.sh /otra/   # otra carpeta del dominio
```

El resultado queda en `idcmusic/build/web`. Hace falta Node: tras compilar se
genera `precache-manifest.json` (los archivos que se guardan para abrir sin
conexión, con su huella SHA-256) y se sella `sw.js` con el identificador de la compilación.

## Probar en local

```bash
python3 tools/mock-backend/server.py 8787
cd idcmusic
fvm flutter run -d chrome --dart-define=API_BASE=http://localhost:8787
```

El mock responde con cabeceras CORS; `acaplayer.info` no, así que desde
`localhost` no se puede usar la API real.

El service worker solo funciona en `localhost` o por HTTPS, y con lo que deja
`build.sh`: con `flutter run` no llega a instalarse.

Los tests del JavaScript no necesitan paquetes:

```bash
node --test 'tools/web/test/*.test.mjs'
```

## Sin conexión

- `sw.js` guarda la app entera la primera vez que se abre con red; después abre
  desde esa copia.
- Las portadas ya vistas quedan guardadas (hasta 400).
- Los cantos descargados suenan desde el navegador, con saltos. Escuchar un canto
  no lo guarda.
- Las llamadas a `webservice.php` van siempre a la red.
- Una versión nueva se descarga entera aparte. Si falla un solo archivo, o no es el
  que dice el manifiesto, sigue la anterior. Se aplica al pedirlo la persona o al cerrar todas las pestañas.

## Publicar

1. Sube el contenido de `idcmusic/build/web/` (no la carpeta) a `app/` en el dominio.
   Sube `sw.js` y `precache-manifest.json` al final: con ellos el navegador
   detecta la versión nueva y pide el resto. Quien entre a media subida no guarda
   nada mezclado: se queda como estaba y lo reintenta en otra visita.
   Los archivos deben llegar byte a byte: sube en modo binario y sin que el
   servidor o un CDN los minifique o modifique. Si uno cambia, no coincide con su
   huella y nadie recibe la versión nueva ni el modo sin conexión.
2. Sirve `sw.js`, `precache-manifest.json`, `index.html`, `flutter_bootstrap.js`
   y `main.dart.js` con `Cache-Control: no-cache`: si no, tras actualizar
   seguiría abriéndose la versión anterior.
3. Abre `https://acaplayer.info/app/` y comprueba que carga el catálogo.

La app llama a la API en el mismo origen que sirve la página, con o sin `www`.
Las rutas llevan `#`, así que el servidor no necesita reglas de reescritura.
Favoritas, listas, historial y la copia del catálogo se guardan en el navegador.
