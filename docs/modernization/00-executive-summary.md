# 00 — Resumen ejecutivo: auditoría y modernización de FaithTunes

**Fecha:** 2026-12-22 · **Repositorio analizado:** `IDCMusic/` (app Flutter en `IDCMusic/idcmusic/`) · **Alcance:** solo análisis y documentación; no se modificó código fuente.

---

## Índice de la documentación

| # | Documento | Contenido |
|---|---|---|
| 00 | [Resumen ejecutivo](00-executive-summary.md) | Este documento |
| 01 | [Análisis del aplicativo actual](01-current-application-analysis.md) | Inventario tecnológico, arquitectura, 32 funcionalidades, flujos, motor de audio, modelo de datos, 24 ítems de deuda técnica |
| 02 | [APIs e integraciones](02-api-and-integrations.md) | 2 operaciones de backend, 3 recursos multimedia, 8 enlaces externos; verificación del backend; viabilidad del BFF |
| 03 | [Experiencia de usuario y pantallas](03-user-experience-and-screens.md) | Auditoría de 13 pantallas, nueva arquitectura de información, 36 pantallas propuestas, design system, diferenciación |
| 04 | [Arquitectura propuesta](04-proposed-architecture.md) | Capas, 14 módulos, arquitectura del reproductor, datos, API, seguridad, estructura y ejemplos |
| 05 | [Evaluación de tecnologías](05-technology-evaluation.md) | Matriz ponderada de 6 alternativas, evaluación de audio, stack recomendado, PoC |
| 06 | [Estrategia de reconstrucción](06-rebuild-and-migration-strategy.md) | Matriz de reutilización (40 componentes), paridad funcional (32), repositorios, migración, fases, lanzamiento |
| 07 | [Roadmap de producto](07-product-roadmap.md) | MoSCoW, Fases 0–5 con épicas, historias y tareas identificadas, estimaciones |
| 08 | [Calidad y pruebas](08-testing-and-quality-strategy.md) | Pirámide de pruebas, 18 escenarios de audio, 12 flujos E2E, KPIs |
| 09 | [Preguntas abiertas y decisiones](09-open-questions-and-decisions.md) | 22 preguntas, 10 ADR |
| 10 | [Plan de la versión 0.1](10-v0.1-stabilization-plan.md) | Estabilización de la app Flutter actual: 47 errores a reproducir y corregir, mejoras del reproductor, plan de 3–4 semanas |
| — | [Registro de progreso](analysis-progress.md) | Método, estado, convenciones de IDs |

---

## Qué es FaithTunes y qué hace hoy

FaithTunes es el nombre de la nueva versión de **"IDC Music"**, una app móvil Flutter de reproducción de **música cristiana a capela** (paquete `church_of_christ`, descripción "application for Acapella music", vínculo con la Iglesia de Cristo de Guatemala). Según el código, hoy la app:

- muestra un catálogo remoto de **colecciones (álbumes)** y **canciones** obtenido de un backend PHP (`webservice.php`) por POST;
- reproduce **una canción a la vez** por streaming HTTP con `assets_audio_player`, con pausa/reanudar;
- permite cambiar **tema claro/oscuro** y color de acento, persistidos localmente;
- ofrece una pantalla de información con enlaces a tiendas, WhatsApp y correo, y un changelog remoto desde GitHub.

Lo que **no** hace, aunque la interfaz lo sugiera: buscar, ver las pistas de un álbum, favoritos, descargas, cola, siguiente/anterior, seek, shuffle, repeat, login, push. Son pantallas vacías o botones sin lógica (01 §1.3: 13 de 32 funcionalidades son stubs, placeholders o abandonadas).

## Estado técnico

| Hallazgo | Evidencia | Clasificación |
|---|---|---|
| **No compila**: importa `flutter_bloc`, `assets_audio_player`, `equatable` e `intl` sin declararlos en `pubspec.yaml` | 01 §1.1.2 | Confirmado por código |
| **Toolchain de 2020**: Dart 2.10 sin null safety, Flutter 1.22, AGP 3.5, Gradle 5.6, jcenter, targetSdk 28, iOS 8.0; Google Play exige targetSdk 36 desde 2026-08-31 | 01 §1.1.3 | Confirmado por código / ejecución (consulta web) |
| **Backend no verificable**: el certificado TLS de `idcrom.homelandplanet.com` pertenece a `acp.org.gt`; ignorando TLS, el servidor devuelve una página anti-bot en lugar de JSON | 02 §2.4 | Confirmado por ejecución |
| **Sin audio en segundo plano en iOS** (sin `UIBackgroundModes`), sin servicio en Android; librería de audio sin releases desde 2023 | 01 §1.5 | Confirmado por código / ejecución |
| Release firmado con clave **debug**; `usesCleartextTraffic=true`; datos personales (teléfono, correo, nombres) en el código | 01 §1.7 | Confirmado por código |
| Sin tests, sin lint, sin CI; prints de depuración con lenguaje ofensivo | 01 §1.7 | Confirmado por código |
| Repositorio con HEAD detached y 56 cambios sin commit (migración provider→bloc solo en disco); 10 commits entre 2020-11 y 2021-01 | 01 §1.0 | Confirmado por ejecución (git) |

**Viabilidad de continuar con la implementación existente: nula en la práctica.** Hacerla compilar y publicable exige migrar a Dart 3 / Flutter 3, reconstruir el proyecto Android/iOS, reemplazar la librería de audio y completar 13 funcionalidades inexistentes: un esfuerzo equivalente a reescribir, sin beneficio de arrastrar la deuda.

## Valor, reutilización y reemplazo

| Mayor valor funcional | Reutilizable | Debe reemplazarse |
|---|---|---|
| El **catálogo** (canciones, álbumes, autores, tags) y la intención de producto (música a capela para adoración) | Contratos de datos `Song`/`Collection`/`Tag`; paleta de azules; textos en español; patrón de grid de álbumes; conocimiento funcional documentado aquí | Todo el código Dart, el proyecto nativo, el motor de audio, el cliente HTTP, la navegación, los assets (37 MB sin uso), el backend PHP (vía BFF) |

**Reutilización estimada: 27,5 % de los componentes** (11 de 40 conservan valor: 3 directamente, 8 adaptados) y **0 % del código** (cambio de lenguaje). Cálculo en 06 §6.1.

## Riesgos principales

1. **Catálogo y backend** (FT-Q-005): si no se recupera el volcado, hay que reconstruir el contenido. Bloqueante.
2. **Derechos de las grabaciones** (FT-Q-006): sin cesión escrita no se puede publicar ni descargar. Bloqueante para la publicación.
3. **Audio en segundo plano en React Native**: mitigado con la PoC de Fase 0 y el plan B (Flutter).
4. **Licencia de `react-native-track-player` V5+** (comercial): fijar 4.x y aislar el motor tras una interfaz.
5. **Equipo de una persona**: el BFF y la app compiten por el mismo tiempo; estimaciones ±35 %.

## Recomendación

| Decisión | Recomendación | Dónde |
|---|---|---|
| Tecnología | **React Native + Expo (development builds, SDK 58) + TypeScript**, con **BFF en NestJS** y cliente generado desde OpenAPI. Puntuación 7,75 frente a 7,55 (Flutter) y 7,45 (nativo); la ventaja proviene de la experiencia del equipo; sin ese criterio Flutter y nativo puntúan más alto, por lo que la elección se **condiciona a una PoC de audio** de 5–8 días. Segunda opción: Flutter 3 + just_audio + audio_service | 05 |
| Arquitectura | Clean Architecture ligera, módulos por funcionalidad, dominio `Queue` en TS puro, motor nativo tras el puerto `AudioEngine`, estado del reproductor alimentado solo por eventos del motor, Zustand + React Query + SQLite/MMKV, biblioteca offline-first | 04 |
| Estrategia | **Reconstrucción completa (opción 3)** en un repositorio nuevo (monorepo app + BFF), publicada como app nueva; el repo Flutter se archiva como referencia. Se descartan: mantener (no compila), refactorizar progresivamente (no hay base ejecutable) e híbrida (no hay módulos nativos rescatables) | 06 |
| MVP | Fases 0–2: catálogo (Inicio, Buscar, álbum, artista), reproductor completo con cola, mini player persistente, background/lock screen, tema, Acerca de; **sin** cuentas ni descargas | 07 |
| Esfuerzo | **Hasta MVP en beta cerrada:** 10–12 semanas (un senior) / 6,5–8 semanas (equipo pequeño). **Hasta 1.0 pública con biblioteca y offline:** 17–21 / 11,5–14 semanas. Incertidumbre ±35 %; +2–4 semanas si hay que reconstruir el catálogo | 06 §6.5, 07 §7.8 |

### Conclusión sobre las cuatro opciones

1. **Mantener y actualizar:** no viable. La app no compila ni es publicable; el motor y el backend no sirven.
2. **Refactorización progresiva:** no viable. No existe una versión ejecutable sobre la que iterar, y cada capa (estado, red, audio, nativo) debe cambiarse a la vez.
3. **Reconstrucción completa:** **recomendada.** El activo real del repositorio es el conocimiento funcional y los contratos de datos, ya capturados en estos documentos.
4. **Híbrida:** no aporta. No hay componentes nativos ni módulos Dart que merezcan convivir con una app nueva.

**Próximos pasos inmediatos (Fase 0, 2–3 semanas):** resolver FT-Q-005 y FT-Q-006 con el propietario del producto; crear el monorepo; ejecutar PoC-01…04 de audio en RN; publicar el contrato OpenAPI v0 del BFF; cerrar los ADR-001…005.
