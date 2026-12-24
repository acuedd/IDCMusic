# Domain: ui

## Purpose
Pantallas y widgets (Inicio, Biblioteca, reproductor, búsqueda, ajustes, tema).

## Conventions

- [UI-01] Textos de interfaz en español, sin i18n.
<!-- added: 2026-12-24 | feature: nybo-init | confidence: high | verified: 2026-12-24 -->
- [UI-02] Colores y tipografía vía AppPalette y GetTextStyle; toda pantalla funciona en tema oscuro y claro.
<!-- added: 2026-12-24 | feature: nybo-init | confidence: high | verified: 2026-12-24 -->
- [UI-03] Listas largas con ListView.builder y SongItem; leer providers con context.select o watch acotado al dato usado.
<!-- added: 2026-12-24 | feature: nybo-init | confidence: high | verified: 2026-12-24 -->

## Patterns
- Provider global en main.dart; ChangeNotifierProvider.value para hojas modales

## Key Files
- idcmusic/lib/main.dart
- idcmusic/lib/ui/page/tab/tab_navigator.dart
- idcmusic/lib/ui/page/tab/home_page.dart
- idcmusic/lib/ui/page/player_page.dart
- idcmusic/lib/ui/widgets/songItem.dart
- idcmusic/lib/utils/palette.dart

## Gotchas
- Un Tooltip dentro de GestureDetector se come el long-press
- One UI (Samsung) oculta los controles de reproducción si las notificaciones están bloqueadas

## Entry Points
- idcmusic/lib/main.dart
- idcmusic/lib/config/routes.dart
