# Deep share: archivos para acaplayer.info

Subir tal cual a la raíz del dominio `https://acaplayer.info/`:

| Archivo | Destino | Para qué |
|---|---|---|
| `.well-known/assetlinks.json` | `/.well-known/assetlinks.json` | Android verifica que la app puede abrir `https://acaplayer.info/s/...` sin preguntar. Debe servirse con `Content-Type: application/json`, sin redirecciones, por https. |
| `s/index.php` + `s/.htaccess` | `/s/` | Página que ve quien no tiene la app: botón para abrir e ir a la tienda. |

## Huellas del certificado

`assetlinks.json` lleva la huella SHA-256 del certificado con el que Play firma la app
que llega al usuario. Si la app usa **Play App Signing**, hay que poner la huella de
"Certificado de clave de firma de la app" que aparece en Play Console → Configuración →
Integridad de la app, además de la clave de subida (ya incluida). Si no se usa Play App
Signing, basta con la huella de `acamusic.jks` que ya está en el archivo.

## Comprobar

```
curl -s https://acaplayer.info/.well-known/assetlinks.json
adb shell pm verify-app-links --re-verify gt.com.acuedd.idcmusic
adb shell pm get-app-links gt.com.acuedd.idcmusic
adb shell am start -a android.intent.action.VIEW -d "https://acaplayer.info/s/123"
adb shell am start -a android.intent.action.VIEW -d "acaplayer://s/123"
```
