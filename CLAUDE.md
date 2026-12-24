<!-- NYBO: Start -->
Extends: @AGENTS.md (universal hard rules, approach check, end-to-end checklist) — which imports `.nybo/memory/CORE.md` and points at `/nybo-explain`. Nothing here repeats it.
<!-- NYBO: End -->

<!-- nybo:managed:start:nybo-import -->
## Project Memory

@.nybo/memory/CORE.md
<!-- nybo:managed:end:nybo-import -->

<!-- nybo:managed:start:stop-and-ask -->
## Stop and Ask First

No explicit approval gates defined. Use judgment.
<!-- nybo:managed:end:stop-and-ask -->

<!-- nybo:managed:start:ai-tools -->
## AI Tooling

Active targets: claude
<!-- nybo:managed:end:ai-tools -->
## Project Memory & Conventions
- **Core memory**: `.nybo/memory/CORE.md` (siempre cargado) y `.nybo/memory/domains/<dominio>.md` (player, catalog, library, ui, network; se cargan por ruta).
- **Conventions**: `.nybo/foundation/conventions.yaml`
- **Architectural decisions**: `.nybo/foundation/adrs/`
- **Stack y comandos**: `.nybo/foundation/stack.yaml` (la app Flutter vive en `idcmusic/`; usar `fvm flutter`).
- La memoria la escribe `/nybo-curate`; no editar a mano `.nybo/memory/`.
