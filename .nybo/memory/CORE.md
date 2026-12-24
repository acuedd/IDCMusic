# CORE.md — Acaplayer
# Always loaded by every nybo skill. Keep under 50 lines.

## Project
Reproductor Android de cantos a capela de la Iglesia de Cristo (Flutter, provider, just_audio + audio_service); catálogo desde acaplayer.info, sin cuenta de usuario, con descargas, letras, listas, historial y Android Auto.

## Working Directory
idcmusic/ (la app Flutter); docs/ en la raíz

## Key Commands
- Dev: `cd idcmusic && fvm flutter run` (mock API: `--dart-define=API_BASE=http://10.0.2.2:8787`)
- Build: `cd idcmusic && fvm flutter build appbundle --release`
- Test: `cd idcmusic && fvm flutter test <carpeta del dominio>` (acotado; la suite entera solo si cabe en presupuesto)
- Lint: `cd idcmusic && fvm flutter analyze --no-pub`

## Stack
- Runtime: Android (iOS compila sin publicarse)
- Framework: Flutter
- Language: Dart
- Backend: API PHP externa (acaplayer.info/webservice.php), fuera de este repo
- Database: SharedPreferences + archivos JSON en documentos de la app
- Auth: ninguna

## Universal Conventions
- Textos de UI, comentarios de código, commits y documentación en español
- Las features salen de develop en ramas feat/<slug> y vuelven por PR a develop; main solo recibe PRs de release con tag vX.Y.Z
- Gates de verificación acotados al dominio tocado (tests de esa carpeta + fvm flutter analyze); la suite completa solo si cabe en el presupuesto
- Sin trailers ni footers de Claude/Anthropic en commits ni PRs
- Siempre fvm flutter (la versión fijada en .fvmrc), nunca flutter directo
- La app no tiene cuenta ni login: nada de Firebase, tokens, identificadores de usuario ni datos personales
- Offline primero: descargas, letras, listas, historial y notas viven en el teléfono y el catálogo cacheado debe funcionar sin red
- El contrato del backend (webservice.php y sus operaciones) es externo: la app se adapta a lo que devuelve, nunca se asume un cambio en el servidor

## Local Development
- **root**: `(no run command detected)`
See `.nybo/foundation/stack.yaml`'s `dev_runbook` for services, ports, test commands, and local auth.

## Active Domains
Source: `.nybo/memory/domains/<name>.md`
player, catalog, library, ui, network

## Notes
- La app Flutter vive en idcmusic/, no en la raíz del repo; docs/ en la raíz guarda brand, TODO de Play Billing y modernización
- Solo Android se publica en Play (4.0.1+55); iOS compila pero no se prueba
- Revisión de rendimiento del 2026-12-24 con hallazgos pendientes: snapshots getter, Inicio observa SongModel entero, JSON en hilo principal, logs de API en release, portadas sin ResizeImage, listas no perezosas
- Conviven http y dio como clientes HTTP
