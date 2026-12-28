#!/usr/bin/env bash
# Prueba en un teléfono Android real que los mandos del sistema (notificación,
# auriculares, Android Auto) siguen vivos tras pausar y reanudar con la app en
# segundo plano. Los tests unitarios no pueden verlo: depende de que Android
# mantenga el servicio de audio en primer plano.
#
# Uso: con una canción SONANDO en Acaplayer y el teléfono conectado por adb,
#   tools/probar-controles-segundo-plano.sh [segundos_en_pausa]
# Con varios dispositivos, exportar ANDROID_SERIAL. No toca el teléfono mientras corre.
set -u
PKG=gt.com.acuedd.idcmusic
PAUSA=${1:-75} # más de un minuto: es lo que tarda Android en parar un servicio inactivo
fallos=0

sesion() { adb shell dumpsys media_session | grep -A14 "$PKG/media-session"; }
estado() { sesion | grep -o -E 'state=[A-Z_]+\(' | head -1 | tr -d '(' | cut -d= -f2; }
titulo() { sesion | grep -o -E 'description=[^,]*' | head -1; }
primer_plano() { adb shell dumpsys activity services "$PKG" | grep -q 'isForeground=true'; }
esperar_estado() { # estado esperado, segundos máximos
  for _ in $(seq "$2"); do [ "$(estado)" = "$1" ] && return 0; sleep 1; done; return 1
}
comprobar() { # descripción, comando...
  local nombre=$1; shift
  if "$@"; then echo "  ok     $nombre"; else echo "  FALLA  $nombre"; fallos=$((fallos + 1)); fi
}

if [ "$(estado)" != PLAYING ]; then
  echo "Pon a sonar una canción en Acaplayer antes de correr la prueba." >&2; exit 2
fi
adb logcat -c
adb shell input keyevent KEYCODE_HOME; sleep 2

echo "Pausa desde segundo plano"
adb shell input keyevent KEYCODE_MEDIA_PAUSE
comprobar "la sesión pasa a pausa" esperar_estado PAUSED 8
comprobar "el servicio sigue en primer plano" primer_plano

echo "Espera de ${PAUSA}s en pausa"
sleep "$PAUSA"
comprobar "el servicio sigue en primer plano tras la espera" primer_plano

echo "Reanudar, siguiente y anterior"
adb shell input keyevent KEYCODE_MEDIA_PLAY
comprobar "reanuda" esperar_estado PLAYING 8
antes=$(titulo)
adb shell input keyevent KEYCODE_MEDIA_NEXT; sleep 4
comprobar "siguiente cambia de canto" test "$(titulo)" != "$antes"
adb shell input keyevent KEYCODE_MEDIA_PREVIOUS; sleep 4
comprobar "sigue sonando tras anterior" esperar_estado PLAYING 8
comprobar "el servicio sigue en primer plano al final" primer_plano

denegado=$(adb logcat -d | grep -c -E "FGS: Disallowed.*$PKG|ForegroundServiceStartNotAllowedException|Stopping service due to app idle.*$PKG")
comprobar "Android no negó ni paró el servicio (avisos: $denegado)" test "$denegado" -eq 0

adb shell input keyevent KEYCODE_MEDIA_PAUSE
[ "$fallos" -eq 0 ] && echo "TODO BIEN" || echo "$fallos comprobación(es) fallaron"
exit "$fallos"
