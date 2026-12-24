<!-- NYBO: Start -->
Universal agent rules for this project — hard rules, approach check, end-to-end checklist. Harness-specific files (`CLAUDE.md`, Cursor rules) extend this one.

## CORE.md

@.nybo/memory/CORE.md

This project uses nybo to run its SDLC through specs — `/nybo-plan`, then `/nybo-build`, then `/nybo-ship`. `/nybo-orchestrate` builds a feature — one spec or several — through dispatched subagents instead. nybo curates its memory under `.nybo/foundation/` and `.nybo/memory/` as features complete. Run `/nybo-explain` for the full lifecycle, trust model, and capability index.
<!-- NYBO: End -->

## Quick Reference

```bash
# Dev
pub (fvm flutter) run dev
# Build
pub (fvm flutter) run build
# Test
pub (fvm flutter) run test
# Lint
pub (fvm flutter) run lint
```

## Project Conventions

<!-- Seeded at init. `nybo curate` will add more after feedback sessions. Do not edit manually. -->
- Textos de UI, comentarios de código, commits y documentación en español
- Las features salen de develop en ramas feat/<slug> y vuelven por PR a develop; main solo recibe PRs de release con tag vX.Y.Z
- Gates de verificación acotados al dominio tocado (tests de esa carpeta + fvm flutter analyze); la suite completa solo si cabe en el presupuesto
- Sin trailers ni footers de Claude/Anthropic en commits ni PRs
- Siempre fvm flutter (la versión fijada en .fvmrc), nunca flutter directo
- La app no tiene cuenta ni login: nada de Firebase, tokens, identificadores de usuario ni datos personales
- Offline primero: descargas, letras, listas, historial y notas viven en el teléfono y el catálogo cacheado debe funcionar sin red
- El contrato del backend (webservice.php y sus operaciones) es externo: la app se adapta a lo que devuelve, nunca se asume un cambio en el servidor

## Project Memory & Conventions

- **Conventions**: `.nybo/foundation/conventions.yaml`
- **Domain map**: `.nybo/foundation/domains.yaml` (per-domain detail: `.nybo/memory/domains/<name>.md`)
- **Architectural decisions**: `.nybo/foundation/adrs/`
