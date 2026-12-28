{{flutter_js}}
{{flutter_build_config}}

// Sin `serviceWorkerSettings`: Flutter registraría el suyo, que se desregistra
// solo, en la misma carpeta que sw.js.
_flutter.loader.load();
