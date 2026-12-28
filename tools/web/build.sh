#!/usr/bin/env bash
# Genera la versión web en idcmusic/build/web.
# Uso: tools/web/build.sh [base]   (base por defecto: /app/; debe empezar y acabar en /)
set -euo pipefail
cd "$(dirname "$0")/../../idcmusic"
fvm flutter build web --release --base-href "${1:-/app/}"
