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

Guía completa, de la compilación a la comprobación. Las publicaciones que solo
cambian la web llevan etiqueta `web-vX.Y.Z` (la primera fue `web-v1.0.0`); las
`vX.Y.Z` son de la app de Android.

### 1. Qué hace falta en tu equipo

- `fvm`, con la versión de Flutter que fija `idcmusic/.fvmrc` (siempre `fvm flutter`).
- Node 20 o posterior, sin paquetes: genera el manifiesto y pasa los tests.
- `rsync` y acceso por SSH al VPS (o un cliente SFTP en modo binario).

No hacen falta el SDK de Android, Xcode ni claves de firma.

### 2. Compilar para producción

Desde la etiqueta, en una copia limpia, para no arrastrar cambios sin commitear:

```bash
git fetch origin --tags
git worktree add ../acaplayer-web web-v1.0.0
cd ../acaplayer-web
cp <checkout principal>/idcmusic/pubspec.lock idcmusic/   # no está versionado
(cd idcmusic && fvm flutter pub get)
node --test 'tools/web/test/*.test.mjs'                   # opcional, segundos
tools/web/build.sh                                        # base /app/
```

La versión web lleva una cinta «WEB x.y.z» en la esquina superior derecha de
todas las pantallas, para reconocerla en las capturas. El número sale de la
etiqueta `web-v…` que se compila (o de `WEB_VERSION=1.2.3 tools/web/build.sh`);
sin etiqueta dice «WEB dev».

Termina con `Cascarón sin conexión: compilación <id>` y deja todo en
`idcmusic/build/web/` (unos 47 MB). No hay que pasar `API_BASE`: en producción la
app llama a la API del mismo dominio que sirve la página.

### 3. Qué se sube

**Todo el contenido de `idcmusic/build/web/`** (el contenido, no la carpeta) a la
carpeta `app/` del sitio, de modo que `index.html` quede en
`https://acaplayer.info/app/index.html`. Nada más: ni código fuente, ni
`tools/`, ni `web/`.

Dos archivos van **al final**: `sw.js` y `precache-manifest.json`. Con ellos el
navegador detecta la versión nueva y pide el resto.

```bash
DESTINO=usuario@servidor:/ruta/al/sitio/app/

# 1) todo menos los dos que avisan de la versión nueva
rsync -av --exclude sw.js --exclude precache-manifest.json \
  idcmusic/build/web/ "$DESTINO"
# 2) los dos últimos
rsync -av idcmusic/build/web/sw.js idcmusic/build/web/precache-manifest.json "$DESTINO"
```

- No uses `--delete` sin `--exclude .htaccess`: borraría la configuración del
  servidor que vive en esa carpeta.
- Los archivos deben llegar **byte a byte**. Con FTP, modo binario. Sin
  minificado, «optimización» ni reescritura por parte del servidor o de un CDN
  (en Cloudflare: Auto Minify y Rocket Loader apagados para `/app/`). La
  compresión gzip o brotli en tránsito no afecta.
- La excepción es `index.html`: hay alojamientos (GoDaddy con cPanel, por
  ejemplo) que le añaden un script propio, así que la app lo guarda tal como
  llega y no le exige huella. El comprobador lo avisa sin darlo por error.
- Quien entre a media subida no guarda nada mezclado: sigue con la versión que
  tenía y lo reintenta en otra visita.

### 4. Qué necesita el servidor (una sola vez)

- **HTTPS.** Sin él no hay service worker, ni instalación, ni modo sin conexión.
- **`Cache-Control: no-cache`** en `sw.js`, `precache-manifest.json`,
  `index.html`, `flutter_bootstrap.js` y `main.dart.js`. Si no, tras publicar
  seguiría abriéndose la versión anterior.
- **`.wasm` servido como `application/wasm`.**
- Sin reglas de reescritura: las rutas de la app llevan `#`.
- La API (`webservice.php`), las portadas y los audios tienen que estar en el
  **mismo dominio** que `/app/`, con o sin `www`. Las descargas sin conexión
  solo aceptan audios de ese origen.

- **PHP con cURL**, para `app/media.php`. Los cantos alojados en Google Drive no
  suenan en un navegador (Drive responde 403 a la página de otro sitio), así que
  la app web los pide a `media.php?id=<id de Drive>`, que los trae desde el
  servidor y los reenvía por tramos. Sale en `build/web` con el resto y se sube
  igual. Solo reenvía audio, solo de los cantos que figuran en el catálogo
  (pide la lista a `webservice.php` y la guarda 10 minutos en la carpeta
  temporal) y solo a páginas del propio sitio. Para probarlo:
  `curl -I 'https://acaplayer.info/app/media.php?id=<id>'` debe dar `200` y
  `audio/...`.

Apache, en `app/.htaccess`:

```apache
<FilesMatch "^(sw\.js|precache-manifest\.json|index\.html|flutter_bootstrap\.js|main\.dart\.js)$">
  Header set Cache-Control "no-cache"
</FilesMatch>
AddType application/wasm .wasm
```

nginx, dentro del `server` del dominio:

```nginx
location ~ ^/app/(sw\.js|precache-manifest\.json|index\.html|flutter_bootstrap\.js|main\.dart\.js)$ {
  add_header Cache-Control "no-cache";
}
location = /app/ { add_header Cache-Control "no-cache"; }
types { application/wasm wasm; }
```

### 5. Comprobar la publicación

```bash
node tools/web/check_deploy.mjs https://acaplayer.info/app/
```

Descarga cada archivo del manifiesto y compara su huella SHA-256, comprueba que
`sw.js` es de la misma compilación y avisa si falta `no-cache`. Debe terminar
en `Todo coincide.`; si no, esa versión no se instalará en ningún navegador.

Después, a mano:

1. Abre `https://acaplayer.info/app/` y comprueba que carga el catálogo.
2. Con la app ya abierta de antes, recarga: abajo aparece «Hay una versión
   nueva» con «Actualizar».
3. Descarga un canto, corta la red (DevTools → Network → Offline) y recarga:
   abre Inicio y el canto suena.

### 6. Volver atrás

Compila la etiqueta anterior y súbela igual. Es una versión nueva para el
navegador (otro identificador), así que se ofrece con «Actualizar».

### Qué queda en el navegador de cada persona

Favoritas, listas, historial, la copia del catálogo y los cantos descargados
viven en el navegador, por dominio. Publicar no los toca. `acaplayer.info` y
`www.acaplayer.info` son almacenes distintos: conviene redirigir uno al otro.
