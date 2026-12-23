# 07 — Roadmap de producto

> Evolución propuesta de FaithTunes, ajustada a los hallazgos del repositorio (documento 01) y a la estrategia de fases (documento 06 §6.5). Identificadores trasladables a Jira/GitHub Issues: **FT-EPIC-nn** (épica), **FT-US-nnn** (historia de usuario), **FT-TASK-nnn** (tarea técnica). Estimaciones en **puntos** (escala Fibonacci; 1 punto ≈ medio día de un senior) y en semanas por fase para **S** (un senior solo) y **E** (equipo pequeño: 2 dev + diseño 50 % + QA 50 %).

---

## 7.1 Priorización MoSCoW

| Must Have (MVP, Fases 0–2) | Should Have (Fase 3) | Could Have (Fase 4) | Won't Have (por ahora) |
|---|---|---|---|
| Catálogo: Home, álbumes, artistas, nuevos lanzamientos (FT-FUNC-003/004/005/006) | Favoritos (014) | Descargas y offline (015/016) | Selector de 19 colores de acento (021) |
| Búsqueda (017) | Playlists personales | Letras en texto | Changelog remoto (024) |
| Reproductor completo: cola, seek, shuffle, repeat, next/prev (007–013) | Historial | Recomendaciones básicas | Música local del dispositivo |
| Mini player persistente (027) | Cuenta opcional (028) | Calidad de audio y almacenamiento | Gapless garantizado / crossfade |
| Background, lock screen, Bluetooth, interrupciones (018/019) | Temporizador de apagado | Letras sincronizadas (P3) | Streaming adaptativo (HLS) |
| Tema claro/oscuro/sistema (020/022) | Onboarding | Push de lanzamientos (029) | Velocidad de reproducción |
| Acerca de, valorar en tienda (023/025) | Perfil | Android Auto / CarPlay | Monetización IAP (hasta decidir FT-Q-008) |
| Pull-to-refresh (026), manejo de errores | Sincronización de biblioteca | Tablet / landscape | Web |
| Estabilidad: Sentry, CI, tests | | Playlists por momento del día, devocionales (Fase 5) | |

---

## 7.2 Fase 0 — Discovery y validación técnica

Objetivo: cerrar las incertidumbres de backend y audio. **S: 2–3 sem · E: 1,5–2 sem.** Dependencias: acceso al hosting (FT-Q-005).

### FT-EPIC-00 Validación técnica

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-TASK-001 | Tarea | Auditoría del repositorio (esta documentación) | Must | — | Documentos 00–09 publicados | — (hecho) |
| FT-TASK-002 | Tarea | Contactar hosting; verificar estado de `idcrom.homelandplanet.com`; obtener código PHP, volcado de BD y medios | Must | — | Informe con inventario del catálogo (nº canciones/álbumes/artistas, formatos, tamaño) o declaración de irrecuperable | 3 |
| FT-TASK-003 | Tarea | Capturar respuestas reales de `songs` y `collections` (si el backend responde) y fijar contrato en `openapi.json` v0 | Must | 002 | Ejemplos JSON reales reemplazan las reconstrucciones de 02 §2.2 | 2 |
| FT-TASK-004 | Tarea | Crear monorepo `faithtunes/` (pnpm, Turborepo, ESLint, TS strict, CI básica) | Must | — | `pnpm lint && pnpm test` verde en CI | 3 |
| FT-TASK-005 | Tarea | Dev build Expo SDK 58 con RNTP 4.x: PoC-01 streaming | Must | 004 | TTFA < 1,5 s Wi-Fi; 30 min sin crash (iOS + Android) | 5 |
| FT-TASK-006 | Tarea | PoC-02 cola 20 pistas: next/prev/seek/shuffle/repeat | Must | 005 | Cambio < 500 ms; estado UI = motor | 5 |
| FT-TASK-007 | Tarea | PoC-03 background, lock screen, Bluetooth, llamada entrante | Must | 005 | 30 min con pantalla bloqueada; controles remotos OK; pausa/reanuda en llamada | 5 |
| FT-TASK-008 | Tarea | PoC-04 persistencia y restauración de cola tras kill | Must | 006 | Restaura en < 1 s | 3 |
| FT-TASK-009 | Tarea | PoC-07 BFF NestJS con `/v1/songs`, `/v1/albums` sobre fixtures/volcado + orval genera cliente | Must | 003, 004 | Cliente generado sin edición manual; app lista datos del BFF | 5 |
| FT-TASK-010 | Tarea | PoC-08 plan B con expo-audio (PoC-01/03) | Should | 005 | Informe comparativo | 3 |
| FT-TASK-011 | Tarea | PoC-05/06 descarga offline y URL expirada (exploratorio) | Could | 006 | Documentar viabilidad | 3 |
| FT-TASK-012 | Tarea | Informe de PoC y decisión de stack (ADR-002, ADR-004) | Must | 005–010 | ADRs en estado Aceptado | 2 |
| FT-TASK-013 | Tarea | Resolver FT-Q-001/002/003/006/009/016/017 con el propietario del producto | Must | — | Documento 09 actualizado | 2 |

Total Fase 0: ≈ 41 puntos.

---

## 7.3 Fase 1 — Fundaciones

Objetivo: base productiva. **S: 3 sem · E: 2 sem.** Depende de Fase 0.

### FT-EPIC-01 Plataforma y CI

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-TASK-020 | Tarea | Configuración Expo (`app.config.ts`, EAS profiles dev/preview/prod, iconos, splash nativo) | Must | 004 | Builds en EAS para iOS y Android | 3 |
| FT-TASK-021 | Tarea | CI: lint, typecheck, Jest, contract tests, build preview en PR; EAS Submit en tag | Must | 020 | Pipeline documentado | 3 |
| FT-TASK-022 | Tarea | Sentry (crashes + performance) con source maps; logger sin PII | Must | 020 | Crash de prueba visible en Sentry | 2 |
| FT-TASK-023 | Tarea | Estructura de features y reglas ESLint de fronteras (04 §4.1.3) | Must | 004 | Import ilegal falla en lint | 2 |

### FT-EPIC-02 Design system

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-TASK-030 | Tarea | Tokens (color, tipografía, espaciado, radios) en Unistyles; temas claro/oscuro/sistema | Must | 023 | Cambio de tema en caliente | 3 |
| FT-TASK-031 | Tarea | Componentes base: Button, IconButton, Text, Cover, Skeleton, Chip, SectionHeader, EmptyState, Snackbar, BottomSheet | Must | 030 | Storybook RN con estados; a11y labels | 8 |
| FT-TASK-032 | Tarea | Componentes musicales: AlbumCard, ArtistCard, TrackRow (estados: sonando, descargado), TrackSheet | Must | 031 | Storybook | 5 |
| FT-TASK-033 | Tarea | Iconografía (Phosphor/Lucide) y logo FaithTunes (depende de FT-Q-002) | Must | — | Assets en 3 densidades | 2 |

### FT-EPIC-03 Navegación y shell

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-US-001 | Historia | Como oyente quiero moverme entre Inicio, Buscar, Biblioteca y Perfil para encontrar música rápido | Must | 031 | 4 tabs; deep links `faithtunes://album/{id}` | 3 |
| FT-TASK-040 | Tarea | Shell de Expo Router con espacio reservado para el mini player; safe areas; padding inferior gestionado | Must | US-001 | Mini player placeholder visible sin tapar contenido | 3 |
| FT-TASK-041 | Tarea | i18n con i18next; archivo `es.json` inicial con los textos heredados (FT-REUSE-034) | Must | — | 0 strings hardcodeados (lint) | 2 |

### FT-EPIC-04 Datos y API

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-TASK-050 | Tarea | BFF v1: módulos catalog (songs, albums, artists, tags, search, home), paginación por cursor, OpenAPI | Must | 009 | OpenAPI publicado; tests e2e | 8 |
| FT-TASK-051 | Tarea | Adaptador legado en el BFF (si FT-Q-005 = recuperado) o importador de volcado | Must | 002 | Catálogo completo en BFF | 5 |
| FT-TASK-052 | Tarea | Almacenamiento de medios (S3-compatible) + CDN; variantes de imagen; (opcional) URLs firmadas | Must | 051 | Audio e imágenes servidos desde CDN con HTTPS válido | 5 |
| FT-TASK-053 | Tarea | Cliente generado (orval + ky), interceptores, `ApiError`, React Query provider con persistencia MMKV | Must | 050 | Hooks tipados; 401 → refresh (preparado) | 3 |
| FT-TASK-054 | Tarea | SQLite (expo-sqlite + Drizzle) con esquema inicial y migraciones; MMKV para settings | Must | 023 | Migration tests | 3 |

Total Fase 1: ≈ 63 puntos.

---

## 7.4 Fase 2 — MVP musical

Objetivo: descubrir → álbum/artista → reproducir con cola en background. **S: 5–6 sem · E: 3–4 sem.** Depende de Fase 1.

### FT-EPIC-05 Descubrimiento

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-US-010 | Historia | Como oyente quiero ver en Inicio nuevos lanzamientos, álbumes, artistas y "Para ti" para empezar a escuchar en un toque | Must | 050, 032 | Secciones con skeleton; error por sección con Reintentar; pull-to-refresh | 5 |
| FT-US-011 | Historia | Como oyente quiero buscar por título, artista, álbum o etiqueta | Must | 050 | Debounce 300 ms; resultados agrupados; estado vacío con sugerencias; historial reciente | 5 |
| FT-US-012 | Historia | Como oyente quiero explorar categorías/etiquetas cuando no sé qué buscar | Must | US-011 | Grid de tags; lista paginada por tag | 3 |
| FT-US-013 | Historia | Como oyente quiero ver un álbum con sus pistas y reproducirlo completo o desde una pista | Must | 050 | Header, Reproducir/Aleatorio, lista con duración e indicador "sonando" | 5 |
| FT-US-014 | Historia | Como oyente quiero ver la página de un artista con sus canciones populares y álbumes | Must | 050 | Reproducir/Aleatorio; discografía | 3 |
| FT-US-015 | Historia | Como oyente quiero un menú contextual en cada canción (reproducir ahora, siguiente, añadir a cola, ir a álbum/artista) | Must | 032 | Bottom sheet accesible | 3 |

### FT-EPIC-06 Reproductor

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-TASK-060 | Tarea | Dominio `Queue` (next/prev/shuffle/repeat) con tests 100 % | Must | — | Suite verde; 5 000 ítems < 50 ms | 3 |
| FT-TASK-061 | Tarea | Puerto `AudioEngine`, adaptador `TrackPlayerEngine`, `FakeAudioEngine` | Must | 060, ADR-004 | Integración con fake; eventos mapeados | 5 |
| FT-TASK-062 | Tarea | `PlaybackStore` (Zustand) alimentado por eventos; persistencia de cola/posición cada 5 s; restauración al arrancar | Must | 061, 054 | S-09 y S-10 (08 §8.3) | 5 |
| FT-TASK-063 | Tarea | Servicio nativo RNTP: foreground service Android, `UIBackgroundModes audio`, media session, audio focus, `pauseOnUnplug`, interrupciones | Must | 061 | S-01…S-05, S-17 | 5 |
| FT-TASK-064 | Tarea | Manejo de errores: reintento ×2, salto automático, mensajes; renovación de URL firmada (S-08) | Must | 062 | S-06, S-08, S-13 | 3 |
| FT-TASK-065 | Tarea | `SourceResolver` (remoto ahora; local en Fase 4) y precarga de la siguiente pista | Must | 061 | Cambio de pista < 300 ms p50 | 2 |
| FT-US-020 | Historia | Como oyente quiero un mini player siempre visible para controlar lo que suena sin perder la navegación | Must | 062, 040 | Swipe up expande; swipe lateral cambia pista; barra de progreso | 5 |
| FT-US-021 | Historia | Como oyente quiero un reproductor completo con portada, progreso, seek, shuffle, repeat, anterior/siguiente | Must | 062 | Seek con scrubbing; estados buffering/error; a11y | 8 |
| FT-US-022 | Historia | Como oyente quiero ver y gestionar la cola (saltar, eliminar, limpiar) | Must | 062 | Lista "Sonando / Siguiente"; persistida | 3 |
| FT-US-023 | Historia | Como oyente quiero controlar la música desde la pantalla bloqueada, la notificación y mis auriculares | Must | 063 | Portada y metadatos correctos; botones funcionan | 2 |

### FT-EPIC-07 Ajustes mínimos y calidad

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-US-030 | Historia | Como usuario quiero elegir tema claro, oscuro o del sistema | Must | 030 | Persistido; oscuro por defecto | 2 |
| FT-US-031 | Historia | Como usuario quiero ver la versión, licencias, privacidad y valorar la app | Must | — | Enlaces correctos; sin datos personales (FT-DEBT-020) | 2 |
| FT-TASK-070 | Tarea | Maestro E2E-01…05, 10, 11; pruebas en 6 dispositivos; KPIs de 08 §8.5 instrumentados | Must | US-020/021 | Suite nightly verde | 5 |
| FT-TASK-071 | Tarea | Beta cerrada: TestFlight + Play Internal, formulario de feedback, staged rollout configurado | Must | 070 | 20–50 testers activos | 2 |

Total Fase 2: ≈ 83 puntos.

---

## 7.5 Fase 3 — Biblioteca personal

Objetivo: guardar y volver. **S: 3–4 sem · E: 2–3 sem.** Depende de Fase 2 y FT-Q-009.

### FT-EPIC-08 Biblioteca local

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-US-040 | Historia | Como oyente quiero marcar canciones y álbumes como favoritos sin crear cuenta | Should | 054 | Persistido local; corazón sincronizado en todas las vistas | 3 |
| FT-US-041 | Historia | Como oyente quiero crear playlists, añadir/quitar/reordenar pistas | Should | 054 | Portada compuesta; drag & drop | 5 |
| FT-US-042 | Historia | Como oyente quiero ver mi historial de reproducción | Should | 062 | Últimas 100, agrupadas por día | 2 |
| FT-US-043 | Historia | Como oyente quiero una pestaña Biblioteca con filtros (favoritos, playlists, álbumes, artistas, historial) | Should | US-040–042 | Chips; estados vacíos con CTA | 3 |
| FT-US-044 | Historia | Como oyente quiero un temporizador de apagado | Should | 062 | S-18 | 2 |
| FT-US-045 | Historia | Como oyente quiero reordenar la cola arrastrando | Should | US-022 | Drag handle; persistido | 2 |

### FT-EPIC-09 Cuenta y sincronización

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-TASK-080 | Tarea | BFF auth: registro/login email, Sign in with Apple/Google, refresh rotativo, eliminación de cuenta | Should | 050 | Tests e2e; OpenAPI | 8 |
| FT-TASK-081 | Tarea | BFF library: favoritos, playlists (operaciones), historial con `updatedAt` | Should | 080 | Tests | 5 |
| FT-US-050 | Historia | Como usuario quiero crear una cuenta o iniciar sesión (o continuar sin cuenta) | Should | 080 | Validación zod; errores claros; a11y | 5 |
| FT-US-051 | Historia | Como usuario quiero que mi biblioteca se sincronice entre dispositivos | Should | 081 | `outbox` offline → online; merge sin pérdida (E2E-06/08) | 5 |
| FT-US-052 | Historia | Como usuario quiero un perfil con mis datos y acceso a Ajustes y Cuenta | Should | US-050 | Editar nombre; cerrar sesión; eliminar cuenta | 3 |
| FT-US-053 | Historia | Como nuevo usuario quiero un onboarding breve que explique la app | Should | 031 | 2–3 pasos; se muestra una vez | 2 |

Total Fase 3: ≈ 45 puntos.

---

## 7.6 Fase 4 — Experiencia avanzada

Objetivo: offline y profundidad; lanzamiento 1.0. **S: 4–5 sem · E: 3 sem.** Depende de Fase 3 y FT-Q-007.

### FT-EPIC-10 Descargas y offline

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-TASK-090 | Tarea | `DownloadManager` (expo-file-system resumible), índice SQLite, política "solo Wi-Fi", limpieza de parciales | Could | 054 | S-11, S-12 | 8 |
| FT-US-060 | Historia | Como oyente quiero descargar álbumes y canciones para escucharlas sin conexión | Could | 090 | Progreso por ítem; icono descargado; modo avión reproduce | 5 |
| FT-US-061 | Historia | Como oyente quiero ver y liberar el espacio usado | Could | 090 | Tamaños reales; "Liberar" funciona | 2 |
| FT-TASK-091 | Tarea | Modo offline: banner, Biblioteca filtra descargas, búsqueda local | Could | 090 | E2E-09 | 3 |

### FT-EPIC-11 Audio y contenido

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-TASK-100 | Tarea | BFF: transcodificación a 2 calidades (AAC 96/192 o Opus) y variantes de streaming | Could | 052, FT-Q-019 | Catálogo con 2 calidades | 5 |
| FT-US-070 | Historia | Como oyente quiero elegir calidad de streaming por Wi-Fi/datos y de descarga | Could | 100 | Ajuste aplicado en la siguiente pista | 3 |
| FT-US-071 | Historia | Como oyente quiero leer la letra de la canción | Could | FT-Q-021 | Texto con scroll; sin datos → estado vacío | 3 |
| FT-US-072 | Historia | Como oyente quiero recomendaciones básicas ("Popular", "Porque escuchaste X") | Could | 081 | Secciones en Inicio | 5 |
| FT-TASK-101 | Tarea | Optimización: precarga según red, limitar datos en móvil, normalización de volumen (evaluar) | Could | 065 | KPIs de batería/datos | 3 |
| FT-TASK-102 | Tarea | Lanzamiento 1.0: staged rollout, fichas de tienda, política de privacidad, Data safety | Could | todo | Publicado | 3 |

Total Fase 4: ≈ 40 puntos.

---

## 7.7 Fase 5 — Diferenciación y crecimiento

Objetivo: identidad FaithTunes. **S: 4–6 sem (primer paquete) · E: 3–4 sem.** Alcance a decidir con FT-Q-008/011/013.

### FT-EPIC-12 Identidad y editorial

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-TASK-110 | Tarea | Back-office mínimo en el BFF para playlists editoriales y etiquetas de intención | Could | 050 | Editor puede publicar una playlist | 8 |
| FT-US-080 | Historia | Como oyente quiero playlists por momento del día (amanecer, culto, noche) | Could | 110 | Sección en Inicio según hora | 3 |
| FT-US-081 | Historia | Como oyente quiero categorías de intención (oración, reflexión, adoración, alabanza) | Could | 110 | Explorar muestra categorías | 3 |
| FT-US-082 | Historia | Como oyente quiero un breve devocional asociado a una playlist | Could | 110 | Texto + versículo; opcional | 5 |
| FT-US-083 | Historia | Como oyente quiero letras sincronizadas y un modo de letra grande para cantar en grupo | Could | US-071 | LRC; alto contraste | 5 |
| FT-US-084 | Historia | Como oyente quiero descubrir artistas independientes y ver su perfil | Could | 110 | Sección "Nuevo del mes" | 3 |

### FT-EPIC-13 Integraciones y crecimiento

| ID | Tipo | Título | Prioridad | Depende de | Criterios de aceptación | Puntos |
|---|---|---|---|---|---|---|
| FT-US-090 | Historia | Como oyente quiero notificaciones de nuevos lanzamientos (opt-in) | Could | 080 | ≤ 1/semana; configurable | 5 |
| FT-US-091 | Historia | Como conductor quiero usar la app en Android Auto / CarPlay | Could | 063 | Aprobación de plataformas; navegación por voz básica | 13 |
| FT-US-092 | Historia | Como oyente quiero compartir una canción o álbum | Could | — | Deep link universal | 2 |
| FT-US-093 | Historia | Como usuario de tablet quiero un layout de dos columnas | Could | 031 | Breakpoints 600/840 | 5 |
| FT-US-094 | Historia | Como oyente quiero playlists colaborativas | Could | 081 | Invitación por enlace; permisos | 8 |
| FT-TASK-120 | Tarea | Monetización (donaciones/IAP) según FT-Q-008 | Could | — | Cumple políticas de tienda | 8 |
| FT-TASK-121 | Tarea | Inglés (i18n) y expansión | Could | 041 | `en.json` completo | 3 |

Primer paquete recomendado de Fase 5: FT-TASK-110, US-080, US-081, US-090, US-092 (≈ 21 puntos).

---

## 7.8 Estimaciones, supuestos e incertidumbre

### Resumen

| Fase | Puntos | Solo senior (semanas) | Equipo pequeño (semanas) |
|---|---:|---|---|
| 0 Discovery | 41 | 2–3 | 1,5–2 |
| 1 Fundaciones | 63 | 3 | 2 |
| 2 MVP musical | 83 | 5–6 | 3–4 |
| **Hasta MVP (beta cerrada)** | **187** | **10–12** | **6,5–8** |
| 3 Biblioteca | 45 | 3–4 | 2–3 |
| 4 Avanzada / 1.0 | 40 | 4–5 | 3 |
| **Hasta 1.0 pública** | **272** | **17–21** | **11,5–14** |
| 5 Primer paquete | ≈ 21–40 | 4–6 | 3–4 |

Velocidad asumida: senior solo ≈ 8 puntos/semana efectivos (incluye BFF, pruebas en dispositivo y gestión de tiendas); equipo ≈ 13–14 puntos/semana (dos desarrolladores con coordinación, QA y diseño en paralelo).

### Supuestos

1. El desarrollador principal domina TS/React/Node/NestJS y dedica tiempo completo (FT-Q-016).
2. Hay acceso a Mac para desarrollo iOS local o se depende de EAS Build (añade latencia de ciclo).
3. El catálogo se recupera por volcado (FT-Q-005). Si hay que reconstruirlo desde fuentes, **+2–4 semanas** en Fases 0–1.
4. Los derechos del catálogo están resueltos antes de la beta abierta (FT-Q-006).
5. La PoC de audio en RN supera los criterios; si falla y se cambia a Flutter, **+2–3 semanas** de re-fundación (Fase 1 se repite en parte).
6. No se incluye el diseño visual detallado (Figma) en los puntos; el equipo "E" lo cubre con el diseñador al 50 %; el senior solo usa el design system de 03 §3.4 directamente.
7. Las revisiones de tiendas (1–7 días) no están en las semanas de desarrollo.
8. Fase 5 depende de curación editorial humana no estimada aquí.

### Incertidumbre

- Fases 0–2: **±35 %** (riesgo dominado por backend y background audio).
- Fases 3–4: **±30 %**.
- Fase 5: **±50 %** (alcance abierto).
- Las cifras son estimaciones de planificación, no compromisos; se recalibran al cerrar la Fase 0 con la velocidad real medida.
