# 06 — Estrategia de reconstrucción y migración

> Estrategia ejecutable para reconstruir FaithTunes tomando el repositorio `IDCMusic/` como fuente de conocimiento. Tecnología destino: React Native + Expo + BFF NestJS (documento 05). Rutas relativas a `IDCMusic/idcmusic/`.

---

## 6.1 Matriz de reutilización

Decisiones: **Reutilizar** (tal cual), **Adaptar** (misma idea, otro código/formato), **Refactorizar** (mismo código mejorado; no aplica al cambiar de lenguaje), **Reescribir** (misma función, nuevo código), **Reemplazar** (otra solución), **Eliminar**, **Investigar**.

| ID | Componente actual | Ubicación | Decisión | Justificación | Nuevo componente | Complejidad | Riesgo |
|---|---|---|---|---|---|---|---|
| FT-REUSE-001 | Modelo `Song` (campos y nombres JSON) | `lib/player/models/songs_model.dart:16-56` | Adaptar | Define el contrato del catálogo; se tipifica en el BFF (`SongDto`) y la entidad `Song` | `packages/api-contract` + `features/catalog/domain` | Baja | Bajo |
| FT-REUSE-002 | Modelo `Collection` (álbum) | `collections_model.dart:23-48` | Adaptar | ídem; `release_date` habilita "Nuevos lanzamientos" | `AlbumDto`, `Album` | Baja | Bajo |
| FT-REUSE-003 | Modelo `Tag` | `songs_model.dart:58-72` | Adaptar | Base para géneros/categorías | `TagDto`, `Tag` | Baja | Bajo |
| FT-REUSE-004 | `AudioPlayerModel` (acopla dominio a librería) | `AudioPlayerModel.dart` | Eliminar | Acoplamiento a `assets_audio_player` | `Queue` + `PlayableTrack` | — | — |
| FT-REUSE-005 | `AudioPlayerModelFactory` (mock country.mp3) | `AudioPlayerModelFactory.dart` | Eliminar | Datos de prueba muertos | Fixtures en tests | — | — |
| FT-REUSE-006 | `IDCRepository` + `Connection` (POST a `webservice.php`) | `idc_api.dart`, `url.dart:37-88` | Reemplazar | Cliente sin tipado, errores como valores, DNS a google.com; el PHP no se expone a la app | Cliente orval + BFF | Media | Medio |
| FT-REUSE-007 | Endpoint `songs` (FT-EP-001) | `idc_api.dart:16-45` | Adaptar / **Investigar** | Contrato útil pero backend no verificable (doc 02 §2.4) | `GET /v1/songs` en BFF (adaptador legado opcional) | Media | **Alto** |
| FT-REUSE-008 | Endpoint `collections` (FT-EP-002) | `idc_api.dart:47-73` | Adaptar / **Investigar** | ídem | `GET /v1/albums` | Media | **Alto** |
| FT-REUSE-009 | Changelog remoto (FT-EP-004) | `url.dart:13`, `changelog.dart` | Eliminar | Contenido de otra app; sin valor para usuarios | Notas de versión en las tiendas | — | — |
| FT-REUSE-010 | URLs de medios `{base}/{path}` | `songs_model.dart:47,53` | Reemplazar | Sin CDN, sin variantes, sin firma | Object storage + CDN, URLs firmadas opcionales | Media | Medio |
| FT-REUSE-011 | `AudioPlayerBloc` (play/pause/open) | `AudioPlayerBloc.dart` | Reescribir | Sin cola, red en cada estado, sin errores | `Queue` (dominio) + `TrackPlayerEngine` + `PlaybackStore` | Alta | Medio |
| FT-REUSE-012 | `AudioCurrentBloc` (comentado; diseño con `Playlist`, `LoopMode`) | `AudioCurrentBloc.dart:1-265` | Eliminar | Código muerto; su intención (cola + loop) ya está en el nuevo diseño | — | — | — |
| FT-REUSE-013 | `MyAudioPlayerRepository` (lista en memoria) | `InMemoryAudioPlayerRepository.dart` | Eliminar | Re-descarga por evento; sin persistencia | SQLite `queue_state` | — | — |
| FT-REUSE-014 | `IDCBloc`, `AlbumBloc`, `SongAlbumBloc`, `ChangeLogBloc` | `lib/bloc/bloc/` | Reemplazar | Lógica duplicada de fetch | React Query hooks generados | Baja | Bajo |
| FT-REUSE-015 | `ThemeBloc` + prefs `theme`/`accentColor`; oscuro por defecto | `theme_change_bloc.dart`, `idc_api.dart:75-81` | Reescribir | Mantener "oscuro por defecto" y selección claro/oscuro/sistema; eliminar 19 acentos | `SettingsStore` (MMKV) | Baja | Bajo |
| FT-REUSE-016 | Rutas y transiciones | `routes.dart`, `page_route_anim.dart` | Reescribir | Expo Router (deep links incluidos); el flujo conceptual (Home→Álbum→Player) se conserva | `app/` routes | Baja | Bajo |
| FT-REUSE-017 | Splash con espera de 2 s | `splash_page.dart` | Reemplazar | Splash nativo sin espera | `expo-splash-screen` | Baja | Bajo |
| FT-REUSE-018 | `TabNavigator` (Online/Descargas/Favoritas/General) | `tab_navigator.dart` | Reescribir | Nueva IA: Inicio/Buscar/Biblioteca/Perfil + mini player | Shell `(tabs)/_layout.tsx` | Media | Bajo |
| FT-REUSE-019 | Home (`PrinciapalScreen`) | `principal_screen.dart` | Reescribir | Secciones por intención; búsqueda real; skeletons | FT-UX-010 | Media | Bajo |
| FT-REUSE-020 | Grid de álbumes (`CarouselCollection`) | `collections_carousel.dart` | Adaptar | Patrón válido (grid 2 columnas) | FT-UX-014 / Biblioteca | Baja | Bajo |
| FT-REUSE-021 | `AlbumPage` | `album_page.dart` | Reescribir | Lista de pistas y Play nunca se implementaron | FT-UX-021 | Media | Bajo |
| FT-REUSE-022 | `PlayerPage` + `Player` + animaciones | `player_page.dart`, `player_carousel.dart`, `anims/` | Reescribir | Slider, tiempos, 5 botones inertes; la portada giratoria se conserva como opción | FT-UX-031 | Alta | Medio |
| FT-REUSE-023 | Placeholders Descargas/Favoritas | `download_page.dart`, `favorite_page.dart` | Eliminar | Vacíos | FT-UX-041/044 | — | — |
| FT-REUSE-024 | Ajustes | `settings_screen.dart` | Reescribir | Agrupación nueva | FT-UX-051 | Baja | Bajo |
| FT-REUSE-025 | Información / About | `about.dart` | Adaptar | Conservar "versión, valorar en tienda, contacto"; quitar datos personales y placeholders | "Acerca de" en Ajustes | Baja | Bajo |
| FT-REUSE-026 | Pantalla Changelog | `changelog.dart` | Eliminar | Ver FT-REUSE-009 | — | — | — |
| FT-REUSE-027 | Diálogos de sponsors / presentación | `dialog_presentation.dart`, `dialog_round.dart` | Eliminar | Nombres y teléfono personales hardcodeados | Pantalla "Apoya el proyecto" (FT-Q-008) | — | — |
| FT-REUSE-028 | Widgets utilitarios (`ListCell`, `HeaderText`, `AppBarCarrousel`, `RowItem`, `RadioCell`, `BlanckPage`) | `lib/utils/widgets/` | Eliminar | Sustituidos por el design system | `shared/ui` | — | — |
| FT-REUSE-029 | Paleta (`#6990AF`, `#73AFB0`, fondos `#121A26`/`#0D1520`) | `theme.dart`, `colors.dart` | Adaptar | Mantener familia de azules profundos como herencia; nueva paleta en 03 §3.4.2 | Tokens de color | Baja | Bajo |
| FT-REUSE-030 | Tipografías (Lato Regular; Nunito, Montserrat, Quicksand, Roboto, HelveticaNeue en `assets/fonts/`) | `assets/fonts/` | Eliminar | Solo un peso de Lato; HelveticaNeue tiene licencia propietaria | Inter / fuente del sistema | — | Bajo |
| FT-REUSE-031 | Imágenes decorativas (`blue/pink/orange/yellow.jpg`, `dancing-man.gif`, `capsule.png`) | `assets/images/`, `assets/icons/` | Eliminar | No referenciadas; 15 MB | — | — | — |
| FT-REUSE-032 | Audios de prueba (`country.mp3`, `country_2.mp3`, 22,6 MB) | `assets/audios/` | Eliminar | Mock; peso del binario | Fixtures cortos (<5 s) en tests | — | — |
| FT-REUSE-033 | `ic_splash.png` (logo IDC Music) | `assets/images/ic_splash.png` | **Investigar** | Si FaithTunes es una marca nueva, se reemplaza; si conserva la identidad IDC, se vectoriza | Logo FaithTunes | Baja | Bajo |
| FT-REUSE-034 | Textos de UI en español ("Para ti", "Ver todos", "Modo oscuro", "Información del app"…) | varios | Reutilizar | Base del archivo `es.json` de i18n | `shared/i18n/es.json` | Baja | Bajo |
| FT-REUSE-035 | Reglas de validación | — | Reescribir | No existen (no hay formularios) | zod schemas en auth/playlists | Baja | Bajo |
| FT-REUSE-036 | Proyecto Android/iOS (Gradle 5.6, AGP 3.5, target 28, iOS 8) | `android/`, `ios/` | Reemplazar | Generado por Expo prebuild | `app.config.ts` + plugins | Baja | Bajo |
| FT-REUSE-037 | Licencia MIT | `IDCMusic/LICENSE` | Reutilizar | Compatible con un repo nuevo (si se desea abierto) | `LICENSE` | — | — |
| FT-REUSE-038 | Conocimiento funcional (flujos, entidades, intención de producto) | documentos 01–03 | Reutilizar | Es el activo principal del repo | Esta documentación | — | — |
| FT-REUSE-039 | Claves `token_user`, `logged` | `idc_api.dart:21`, `main_screen.dart:18` | Eliminar | Auth nunca implementada | Sesión en SecureStore | — | — |
| FT-REUSE-040 | Comprobación de red por DNS a google.com | `url.dart:54` | Reemplazar | Latencia y dependencia externa | `NetInfo` + `onlineManager` | Baja | Bajo |

**Resumen de la matriz (40 componentes):** Reutilizar 3 · Adaptar 8 · Reescribir 9 · Reemplazar 7 · Eliminar 13 (dos de los "Adaptar" llevan además "Investigar"). **Porcentaje de reutilización: 27,5 % (11/40) de los componentes conservan valor** (3 directamente, 8 adaptados: contratos de datos, paleta, grid, About, textos). **Código Dart reutilizable literalmente: 0 %** por cambio de lenguaje; lo que se porta es conocimiento y contratos.

---

## 6.2 Matriz de paridad funcional

Todas las funcionalidades FT-FUNC del documento 01 tienen decisión. Prioridad MoSCoW del roadmap (documento 07). Estado inicial: "Pendiente".

| ID actual | Funcionalidad actual | Nueva implementación | Pantalla | Endpoint | Prioridad | Criterio de aceptación | Estado |
|---|---|---|---|---|---|---|---|
| FT-FUNC-001 | Splash 2 s | Splash nativo + restauración de sesión | FT-UX-001 | — | Must | Interactivo < 1,5 s; sin espera artificial | Pendiente |
| FT-FUNC-002 | 4 tabs (2 vacíos) | Shell Inicio/Buscar/Biblioteca/Perfil + mini player | FT-UX-010/011/040/050 | — | Must | Ningún tab vacío; mini player visible con cola | Pendiente |
| FT-FUNC-003 | Carrusel de álbumes | Sección "Álbumes" + "Nuevos lanzamientos" | FT-UX-010 | `GET /v1/albums` | Must | Portadas con skeleton; tocar → álbum | Pendiente |
| FT-FUNC-004 | "Para ti" (todas las canciones) | Sección "Para ti" (popular/recientes hasta tener señales) | FT-UX-010 | `GET /v1/songs?sort=` | Must | Lista paginada; long-press contextual | Pendiente |
| FT-FUNC-005 | Ver todos los álbumes | Grid paginado con orden | FT-UX-014 | `GET /v1/albums?page=` | Should | Scroll infinito sin saltos | Pendiente |
| FT-FUNC-006 | Detalle de álbum (roto) | Detalle completo con pistas y Play/Aleatorio | FT-UX-021 | `GET /v1/albums/{id}` | Must | Tocar pista N reproduce desde N | Pendiente |
| FT-FUNC-007 | Reproducción streaming | `TrackPlayerEngine` + cola | FT-UX-031 | `GET` media CDN | Must | Audio < 1,5 s Wi-Fi; sin reabrir la misma pista | Pendiente |
| FT-FUNC-008 | Pausa/reanudar (bug isPlaying) | Estado desde el motor | FT-UX-030/031 | — | Must | Botón refleja el estado real el 100 % | Pendiente |
| FT-FUNC-009 | Next/prev (inertes) | `Queue.next/prev` | FT-UX-031 | — | Must | Cambio < 500 ms; funciona desde lock screen | Pendiente |
| FT-FUNC-010 | Seek (slider fijo) | Seekbar real con scrubbing | FT-UX-031 | — | Must | Posición y duración reales | Pendiente |
| FT-FUNC-011 | Shuffle (stub) | Shuffle en `Queue` | FT-UX-031 | — | Must | Pista actual se mantiene; reversible | Pendiente |
| FT-FUNC-012 | Repeat (stub) | off/queue/track | FT-UX-031 | — | Must | Ciclo de 3 estados | Pendiente |
| FT-FUNC-013 | Cola (stub) | Pantalla de cola con reordenar | FT-UX-032 | — | Must (ver) / Should (reordenar) | Persistida; drag & drop | Pendiente |
| FT-FUNC-014 | Favoritos (vacío) | Favoritos locales + sync con cuenta | FT-UX-041 | `/v1/me/favorites` | Should | Funciona sin cuenta; sincroniza al iniciar sesión | Pendiente |
| FT-FUNC-015 | Descargas (vacío) | Descargas por álbum/canción | FT-UX-044 | URLs firmadas | Could (Fase 4) | Reproduce en modo avión | Pendiente |
| FT-FUNC-016 | Offline (inexistente) | Biblioteca y descargas offline | FT-UX-040/044 | — | Could | Banner sin conexión; sin crashes | Pendiente |
| FT-FUNC-017 | Búsqueda (inerte) | Búsqueda remota + local | FT-UX-011/012 | `GET /v1/search` | Must | Debounce 300 ms; resultados por tipo | Pendiente |
| FT-FUNC-018 | Notificación de reproducción | Media session nativa (RNTP) | SO | — | Must | Controles en notificación y lock screen | Pendiente |
| FT-FUNC-019 | Pausa al desconectar auriculares | Audio focus + `pauseOnUnplug` nativo | SO | — | Must | Pausa en unplug; reanuda tras llamada si estaba sonando | Pendiente |
| FT-FUNC-020 | Modo oscuro | Claro/oscuro/sistema | FT-UX-051 | — | Must | Persistido; oscuro por defecto | Pendiente |
| FT-FUNC-021 | 19 colores de acento | **Se retira** a favor de la paleta de marca | — | — | Won't | Decisión de diseño (03 §3.4) | Decidido |
| FT-FUNC-022 | Persistencia de preferencias | `SettingsStore` en MMKV | — | — | Must | Sobrevive reinicio | Pendiente |
| FT-FUNC-023 | Información de la app | "Acerca de" en Ajustes | FT-UX-051 | — | Must | Versión, licencias OSS, privacidad | Pendiente |
| FT-FUNC-024 | Changelog remoto | **Se retira** | — | — | Won't | Notas de versión en tiendas | Decidido |
| FT-FUNC-025 | Enlaces tienda/autor/WhatsApp/mail | Valorar en tienda + contacto vía web/formulario | FT-UX-051 | — | Should | Sin datos personales en el binario | Pendiente |
| FT-FUNC-026 | Pull-to-refresh | Pull-to-refresh por pantalla, también en error | FT-UX-010/014 | — | Must | Refresca sin ocultar contenido | Pendiente |
| FT-FUNC-027 | Mini player (comentado) | Mini player persistente | FT-UX-030 | — | Must | Visible en todas las rutas con cola | Pendiente |
| FT-FUNC-028 | Login (abandonado) | Auth opcional (email + Apple/Google) | FT-UX-003–005 | `/v1/auth/*` | Should (Fase 3) | Escucha sin cuenta; cuenta para guardar | Pendiente / depende FT-Q-009 |
| FT-FUNC-029 | Push (vacío) | Push opt-in para lanzamientos | — | `/v1/devices` | Could (Fase 5) | Opt-in explícito | Pendiente |
| FT-FUNC-030 | Chequeo de red por DNS | `NetInfo` | — | — | Must | Sin peticiones a google.com | Pendiente |
| FT-FUNC-031 | Disco giratorio | Opción visual en el reproductor (respeta reducir movimiento) | FT-UX-031 | — | Could | Desactivable | Pendiente |
| FT-FUNC-032 | Diálogo de sponsors | Pantalla "Apoya el proyecto" sin nombres personales | FT-UX-051 | — | Could | Depende de FT-Q-008 | Pendiente |

---

## 6.3 Estrategia de repositorios

| Opción | Ventajas | Inconvenientes | Veredicto |
|---|---|---|---|
| Mismo repo, misma rama | Historial continuo | El árbol actual está sucio (56 cambios sin commit, HEAD detached); mezcla Flutter y RN; CI confusa | No |
| Mismo repo, nueva rama | Fácil comparar | Las ramas divergen para siempre; `main` seguiría siendo Flutter | No |
| Mismo repo, nueva carpeta (`apps/mobile`) junto a `idcmusic/` | Un solo lugar | Arrastra 37 MB de assets muertos y un proyecto que no compila; confunde a herramientas (pnpm, EAS) | No |
| **Repositorio nuevo, monorepo `faithtunes/`** (apps/mobile, apps/bff, packages/*) | Independencia tecnológica; CI limpia; contrato OpenAPI compartido entre app y BFF; historial desde cero con convenciones | Pierde el historial de 10 commits (sin valor operativo; se conserva como referencia) | **Sí** |
| Multi-repo (app y BFF separados) | Despliegues independientes | Duplicación del contrato; cambios atómicos imposibles | No, mientras el equipo sea pequeño |

Acciones: (1) hacer un último commit en `IDCMusic/` con el árbol actual y etiquetarlo `legacy-flutter-final` para preservar la referencia; (2) archivar el repo (solo lectura) con un README que enlace a esta documentación; (3) crear `faithtunes/` con pnpm workspaces + Turborepo; (4) copiar `docs/modernization/` al nuevo repo.

---

## 6.4 Migración de información

| Dato | ¿Existe hoy? | Estrategia |
|---|---|---|
| Usuarios | No (sin auth) | Nada que migrar. Registro nuevo opcional |
| Sesiones | No | — |
| Favoritos / Playlists / Historial | No (placeholders) | — |
| Preferencias (`theme`, `accentColor`) | Sí, en SharedPreferences de la app Flutter | **No migrar.** Es una preferencia binaria; el usuario la vuelve a elegir. Leer SharedPreferences desde la app RN exigiría conservar el mismo applicationId e implementar lectura nativa, coste injustificado |
| Descargas | No | — |
| Identificadores de canciones (`id_resource`, `id` de colección) | Sí, en el backend | **Conservar** en el BFF como `legacyId` para trazabilidad con el catálogo original, si se recupera |
| Catálogo (metadatos y archivos de audio) | En el backend no verificable | **Prioridad de Fase 0**: obtener volcado de la base de datos y de los medios; si no es posible, reconstruir el catálogo desde las fuentes originales (FT-Q-005) |

### Compatibilidad con instalaciones existentes

| Aspecto | Hallazgo | Decisión |
|---|---|---|
| applicationId Android | `gt.com.acuedd.idcmusic` (`build.gradle:41`); `Url.playStore` apunta a `gt.com.acuedd.church_of_christ` | Si existe una ficha publicada bajo `gt.com.acuedd.idcmusic` y se quiere que los usuarios actuales reciban la nueva app como **actualización**, hay que conservar ese id **y** la clave de firma original. Pero el release actual está firmado con la clave **debug** (`build.gradle:63`), lo que sugiere que no hubo publicación real desde este repo o que la clave de subida está fuera del repo. **Investigar** (FT-Q-003) |
| Bundle id iOS | `gt.com.acuedd.idcmusic`; App Store id `1482988461` en `url.dart:18` | Mismo criterio; si la app sigue en App Store bajo ese bundle, publicar FaithTunes como actualización requiere la misma cuenta de desarrollador |
| Nombre | "IDC Music" → "FaithTunes" | El cambio de nombre es posible en una actualización; el cambio de id no (sería una app nueva) |
| Recomendación | Si no hay base instalada significativa (sin datos de analítica, sin forma de saber), **publicar FaithTunes como app nueva** con ids propios (`com.faithtunes.app`) y retirar la antigua. Decisión en FT-Q-003 |

---

## 6.5 Plan de reconstrucción por fases

Estimaciones para **un desarrollador senior solo (S)** y para **un equipo pequeño (E)** = 2 desarrolladores + diseñador 50 % + QA 50 %. Semanas de calendario. Supuestos en el documento 07 §7.8.

### Fase 0 — Discovery y validación técnica

| Campo | Detalle |
|---|---|
| Objetivo | Eliminar las dos incertidumbres mayores: backend/catálogo y audio en RN |
| Alcance | PoC-01…08 (doc 05 §5.4); contacto con el hosting; volcado del catálogo; decisión de stack; decisiones FT-Q-001…010 |
| Actividades | Dev build Expo con RNTP; BFF NestJS esqueleto con `/v1/songs` y `/v1/albums` sobre fixtures o volcado; pruebas en 2 iPhone + 2 Android físicos; informe de PoC |
| Dependencias | Acceso al hosting y al código del backend PHP (si existe) |
| Entregables | Repo `faithtunes/` creado; informe PoC con métricas; ADR-001…005 firmados; catálogo de prueba (≥ 50 canciones) |
| Criterios de aceptación | Todos los criterios de PoC-01…04 cumplidos; contrato OpenAPI v0 publicado |
| Riesgos | Backend irrecuperable (→ reconstruir catálogo); RNTP falla en background iOS (→ plan B expo-audio o Flutter) |
| Complejidad | Media |
| Esfuerzo | S: 2–3 sem · E: 1,5–2 sem |
| Pruebas | Manuales en dispositivo con checklist; medición de tiempos |

### Fase 1 — Fundaciones

| Campo | Detalle |
|---|---|
| Objetivo | Esqueleto productivo de la app y del BFF |
| Alcance | Monorepo, CI (lint, typecheck, tests, EAS build), design system (tokens + 10 componentes base), shell de navegación con tabs y mini player vacío, cliente API generado, SQLite + MMKV, i18n `es`, Sentry, BFF v1 catálogo (songs, albums, artists, tags, search) + adaptador legado si aplica + CDN de medios |
| Dependencias | Fase 0 |
| Entregables | App instalable (TestFlight/Internal) que muestra Home con datos reales del BFF; Storybook de componentes; OpenAPI v1 |
| Criterios | CI verde; cobertura de dominio ≥ 80 %; Home carga en < 1 s con caché |
| Riesgos | Sobre-ingeniería del DS; retraso del BFF |
| Complejidad | Media |
| Esfuerzo | S: 3 sem · E: 2 sem |
| Pruebas | Unit + contract tests (orval + MSW) + 1 flujo Maestro (arranque) |

### Fase 2 — MVP musical

| Campo | Detalle |
|---|---|
| Objetivo | Paridad y superación del flujo principal: descubrir → álbum/artista → reproducir con cola, en background |
| Alcance | FT-UX-010, 011, 012, 020, 021, 022, 030, 031, 032, 051 (mínimo); `Queue`, `TrackPlayerEngine`, `PlaybackStore`, persistencia de cola, errores y reintentos, media session, audio focus |
| Dependencias | Fase 1 |
| Entregables | Beta cerrada (20–50 usuarios) |
| Criterios | Matriz de paridad: todas las FT-FUNC "Must" en estado Hecho; KPIs de 08 §8.5 medidos en beta |
| Riesgos | Edge cases de background en Android (OEM killers); expiración de URLs si se firman |
| Complejidad | Alta |
| Esfuerzo | S: 5–6 sem · E: 3–4 sem |
| Pruebas | Unit `Queue` 100 %; integration con `FakeAudioEngine`; Maestro: reproducir álbum, lock screen, llamada simulada; pruebas en 6 dispositivos |

### Fase 3 — Biblioteca personal

| Campo | Detalle |
|---|---|
| Objetivo | Guardar y volver: favoritos, playlists, historial, cuenta opcional |
| Alcance | FT-UX-040–043, 045, 050, 003–005, 035/036 (temporizador); BFF auth + library + sync (`outbox`) |
| Dependencias | Fase 2; decisión FT-Q-009 |
| Entregables | Beta abierta |
| Criterios | Biblioteca funciona sin cuenta; al iniciar sesión se fusiona sin pérdida; conflicto resuelto por `updatedAt` |
| Riesgos | Sync y conflictos; requisitos de Apple (Sign in with Apple, eliminar cuenta) |
| Complejidad | Media-alta |
| Esfuerzo | S: 3–4 sem · E: 2–3 sem |
| Pruebas | Unit sync/merge; integration SQLite; Maestro: crear playlist, favorito offline → online |

### Fase 4 — Experiencia avanzada

| Campo | Detalle |
|---|---|
| Objetivo | Offline y profundidad |
| Alcance | FT-UX-044, 052, 053 (descargas, calidad, almacenamiento), letras en texto (033), recomendaciones básicas (015), optimización de audio (precarga por red, normalización P3) |
| Dependencias | Fase 3; FT-Q-007 (derechos de descarga) |
| Entregables | Lanzamiento público 1.0 |
| Criterios | PoC-05/06 en producción; espacio y "liberar" correctos; sin crash por falta de espacio |
| Riesgos | Derechos; tamaño de almacenamiento; transcodificación de bitrates en el BFF |
| Complejidad | Alta |
| Esfuerzo | S: 4–5 sem · E: 3 sem |
| Pruebas | Modo avión, disco lleno simulado, cambio de red |

### Fase 5 — Diferenciación y crecimiento

| Campo | Detalle |
|---|---|
| Objetivo | Identidad FaithTunes |
| Alcance | Playlists por momento del día, categorías de intención, devocionales, letras sincronizadas, artistas independientes, push, Android Auto/CarPlay, tablet, monetización (si aplica) |
| Dependencias | Fase 4; curación editorial; decisiones FT-Q-008/011/013 |
| Entregables | Releases incrementales |
| Criterios | Métricas de retención D7/D30 definidas en 07 |
| Riesgos | Dispersión de alcance |
| Complejidad | Variable |
| Esfuerzo | S: 4–6 sem (primer paquete) · E: 3–4 sem |
| Pruebas | Por feature |

### Totales orientativos

| Hito | Solo senior | Equipo pequeño |
|---|---|---|
| Fin Fase 2 (MVP en beta cerrada) | 10–12 semanas | 6,5–8 semanas |
| Fin Fase 4 (1.0 pública) | 17–21 semanas | 11,5–14 semanas |
| Fin primer paquete Fase 5 | 21–27 semanas | 14,5–18 semanas |

Incertidumbre ±35 % (ver 07 §7.8). El mayor factor es el backend: si hay que reconstruir el catálogo y los medios desde cero, sumar 2–4 semanas a Fase 0/1.

---

## 6.6 Estrategia de lanzamiento

| Etapa | Qué | Cómo | Criterio para avanzar |
|---|---|---|---|
| Pruebas internas | Equipo + 5 personas de confianza, dispositivos variados | EAS Build canal `internal`; TestFlight interno; Play Internal testing | 0 crashes en 7 días; checklist de audio de 08 §8.3 al 100 % |
| Beta cerrada | 20–50 usuarios de la comunidad (congregación) | TestFlight externo + Play Closed testing; formulario de feedback en la app | Crash-free sessions ≥ 99 %; KPIs de audio dentro de objetivos |
| Beta abierta | Tras Fase 3 | Play Open testing; TestFlight público (10k) | Retención D7 medida; backlog de bugs P0/P1 vacío |
| Validación de paridad | Recorrer la matriz 6.2 con QA en 6 dispositivos | Checklist firmado | 100 % Must en Hecho |
| Monitoreo | Sentry (crashes, ANR, performance), métricas de audio custom (tiempo a primer audio, buffering, errores por pista), analítica opt-in | Dashboards + alertas | Alertas configuradas antes de la beta abierta |
| Compatibilidad entre versiones | BFF versionado `/v1`; cabecera `X-App-Version`; `minSupportedVersion` que la app consulta al arrancar para forzar actualización suave | — | Contrato publicado |
| Rollback | Tiendas: staged rollout 10 % → 50 % → 100 % en Play; "phased release" en App Store; halt en < 1 h. JS: EAS Update con rollback a la actualización anterior. BFF: despliegue blue/green | Runbook escrito en Fase 1 | Runbook probado en beta |
| Publicación | App Store (revisión: background audio justificado, eliminación de cuenta si hay registro, privacidad) y Google Play (targetSdk 36, Data safety, política de audio en background) | Checklists por tienda | Aprobación |
| App antigua | Si existe en tiendas: actualizar su ficha con aviso y enlace a FaithTunes durante 90 días; luego retirar | — | — |
