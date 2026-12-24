# Documentación de modernización: léase esto primero

**Advertencia (2026-12-23).** Los documentos `00` a `11`, el plan v0.1 y la rama
`feature/v0.1-stabilization` se escribieron contra el commit `d1d32f0` (enero de 2021,
versión 3.0.0+14), que era lo que estaba checkout en la máquina. **No era la app real.**
La app real está en `origin/develop` (versión 3.5.8+46, mayo de 2022), 81 commits más
adelante, con descargas, artistas, búsqueda, daily mixes, anotaciones, login con Google,
notificaciones push y compartir.

Por eso:

- Lo que esos documentos dicen de "la app actual" describe la versión de 2021 y está
  desactualizado en todo lo que develop añadió. Sirven como referencia de la migración de
  toolchain, el motor de audio y las decisiones de arquitectura, no como inventario.
- El inventario real y el plan vigente están en
  [12-develop-inventory-and-port-plan.md](12-develop-inventory-and-port-plan.md).
- La rama de trabajo vigente es `feature/v0.1-from-develop`, creada desde `develop`.
  `feature/v0.1-stabilization` se conserva solo como fuente de código para portar.
- El análisis para leer el catálogo desde Google Drive sin backend y retirar el login con
  Google está en [13-drive-catalog-no-backend.md](13-drive-catalog-no-backend.md).
