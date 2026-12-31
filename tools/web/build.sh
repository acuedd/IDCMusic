#!/usr/bin/env bash
# Genera la versión web en idcmusic/build/web.
# Uso: tools/web/build.sh [base]   (base por defecto: /app/; debe empezar y acabar en /)
set -euo pipefail
cd "$(dirname "$0")/../../idcmusic"
# Sin CDN: CanvasKit sale de la compilación y no de gstatic.com, o sin red no
# habría con qué dibujar.
# Versión que muestra la cinta «WEB x.y.z»: la de la etiqueta `web-v…` que se
# está compilando, o `WEB_VERSION` si se da; sin etiqueta, «dev».
version="${WEB_VERSION:-$(git describe --tags --exact-match --match 'web-v*' 2>/dev/null | sed 's/^web-v//' || true)}"
version="${version:-dev}"
fvm flutter build web --release --no-web-resources-cdn --base-href "${1:-/app/}" \
  --dart-define=WEB_VERSION="$version"
echo "Versión web: $version"

# Lista del cascarón e identificador de la compilación para el service worker.
# El identificador cuenta la plantilla de sw.js, no una sellada antes.
cp web/sw.js build/web/sw.js
build_id="$(node ../tools/web/gen_precache.mjs build/web)"
sed "s/__BUILD_ID__/$build_id/" web/sw.js > build/web/sw.js
echo "Cascarón sin conexión: compilación $build_id"
