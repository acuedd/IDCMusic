# Domain: network

## Purpose
Cliente HTTP hacia webservice.php (Dio) y descarga de archivos (http).

## Conventions

- [NETWORK-01] Las operaciones se identifican por UUID en Connection.myOperations y el servidor responde con valido/razon; no se añaden operaciones que el backend no tenga.
<!-- added: 2026-12-24 | feature: nybo-init | confidence: high | verified: 2026-12-24 -->
- [NETWORK-02] Los logs de peticiones y respuestas van envueltos en kDebugMode; nunca se interpola la respuesta completa en release.
<!-- added: 2026-12-24 | feature: nybo-init | confidence: high | verified: 2026-12-24 -->

## Patterns
- API_BASE por --dart-define para apuntar al mock local (puerto 8787)

## Key Files
- idcmusic/lib/utils/url.dart
- idcmusic/lib/service/base_repository.dart
- idcmusic/lib/config/net/api.dart

## Gotchas
- El servidor a veces responde JSON con Content-Type text/html; Connection._decode lo decodifica a mano

## Entry Points
- idcmusic/lib/utils/url.dart
