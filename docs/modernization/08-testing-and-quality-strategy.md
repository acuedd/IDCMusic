# 08 — Estrategia de calidad y pruebas

> Estrategia para FaithTunes (React Native + Expo + BFF NestJS). Diferencia lo **medido** en la app actual (muy poco: no es ejecutable) de los **objetivos** de la nueva versión.

---

## 8.1 Situación de partida

| Aspecto | App actual | Evidencia |
|---|---|---|
| Pruebas automatizadas | **Ninguna** (`test/` ausente, 0 `*_test.dart`) | documento 01 §1.1.1 |
| Lint | Ninguno (`analysis_options.yaml` ausente) | ídem |
| CI | Ninguna | ídem |
| Crash reporting / analítica | Ninguno | grep en `lib/` |
| Métricas de rendimiento medidas | **Ninguna disponible**: la app no compila con su `pubspec.yaml` y el backend no responde JSON (02 §2.4); no se pudo medir tiempo de arranque, tiempo a primer audio, etc. | documento 01 FT-DEBT-001/003 |

Todas las métricas de §8.5 son, por tanto, **objetivos**; la columna "actual" se declara "no medible".

---

## 8.2 Pirámide de pruebas

| Nivel | Alcance | Herramientas | Cobertura objetivo | Dónde corre |
|---|---|---|---|---|
| Unitarias | Dominio (`Queue`, mappers, reglas de sync), casos de uso, stores | Jest, `@testing-library/react-native` para hooks | Dominio del reproductor **100 %**; resto ≥ 80 % líneas | PR (CI) |
| Componentes | Componentes del design system y pantallas con datos mock | RNTL + MSW (mocks generados por orval) + Storybook RN para revisión visual | Todos los componentes de `shared/ui`; estados loading/empty/error de cada pantalla | PR |
| Integración | Casos de uso con `FakeAudioEngine`, SQLite en memoria, React Query real | Jest | Flujos: play/next/persist/restore; favoritos offline→online; descargas | PR |
| Contratos API | Cliente generado vs. OpenAPI del BFF; BFF vs. su propio esquema | orval + MSW; en el BFF `supertest` + validación de respuesta contra OpenAPI | 100 % de endpoints v1 | PR (app y BFF) |
| E2E | Flujos críticos en dispositivo/simulador | Maestro (YAML) sobre dev build; EAS Workflows o GitHub Actions con emulador Android + simulador iOS | 8–12 flujos (lista en §8.4) | Nightly + pre-release |
| Regresión | Suite E2E completa + checklist manual de audio en dispositivos físicos | Maestro Cloud o granja propia; checklist | Antes de cada release | Release |
| Accesibilidad | Etiquetas, orden de foco, contraste, tamaño dinámico | ESLint a11y, `accessibilityLabel` obligatorio en lint; revisión manual con VoiceOver/TalkBack; Maestro `assertVisible` con labels | Pantallas P0 | PR + release |
| Rendimiento | Arranque, TTFA, cambio de pista, FPS en listas | `react-native-performance`, Sentry Performance, Flashlight (Android), Xcode Instruments | KPIs de §8.5 | Nightly en dispositivo de referencia |
| Memoria | Fugas en reproductor y listas largas | Xcode Instruments (Leaks), Android Studio Profiler; sesión de 60 min | Sin crecimiento > 10 % en 60 min | Pre-release |
| Batería | Consumo en reproducción con pantalla apagada | Xcode Energy Log, Android Battery Historian | §8.5 | Pre-release |
| Conectividad | Sin red, red lenta, cambio Wi-Fi↔datos, URL expirada | Network Link Conditioner, Android emulator network throttle, MSW con fallos inyectados | Escenarios de §8.3 | Integración + E2E |
| Dispositivos físicos | Matriz mínima: iPhone gama media (3 años), iPhone reciente, Android gama baja (2 GB RAM, Android 10), Android gama media (Android 13), Android reciente (Android 15/16), Samsung con One UI (killer de background) | Granja propia + BrowserStack/Firebase Test Lab | Checklist §8.3 | Release |

---

## 8.3 Escenarios específicos de una app musical

Cada escenario tiene un resultado esperado verificable; se automatizan los marcados con (A), el resto son manuales en dispositivo.

| # | Escenario | Resultado esperado | Nivel |
|---|---|---|---|
| S-01 | Recibir una llamada durante la reproducción | Pausa al sonar; al colgar reanuda automáticamente si estaba sonando (iOS: `AVAudioSession` interruption ended con `shouldResume`); posición conservada | Manual (A parcial con `simctl`/`adb` telephony en Android) |
| S-02 | Desconectar los audífonos (cable o BT) | Pausa inmediata; no reanuda sola; mini player muestra "pausado" | Manual |
| S-03 | Conectar un dispositivo Bluetooth | El audio migra sin reiniciar la pista; controles AVRCP (play/pause/next/prev) funcionan; metadatos visibles en el coche/auricular | Manual |
| S-04 | Bloquear el teléfono | Audio continúa ≥ 30 min; lock screen muestra portada, título, artista, progreso y controles | Manual + (A) Maestro: `pressKey Lock`, esperar, `assert` estado |
| S-05 | Cambiar de aplicación | Audio continúa; al volver, UI sincronizada con la posición real | (A) Maestro `launchApp` otra app |
| S-06 | Perder la conexión a Internet en streaming | Reproduce lo bufferizado; muestra "Sin conexión"; al volver la red reanuda sin intervención; si falla, error con Reintentar/Saltar | (A) integración con MSW; manual |
| S-07 | Cambiar Wi-Fi → datos y viceversa | Sin corte perceptible (> 2 s); si hay URL firmada se renueva; respeta "solo Wi-Fi" para descargas | Manual |
| S-08 | Expirar una URL de reproducción (403) | El motor pide URL nueva al BFF y reanuda en la misma posición; máximo 1 reintento visible | (A) integración con `FakeAudioEngine` + MSW 403 |
| S-09 | Cerrar inesperadamente la app (kill) durante la reproducción | Al reabrir, mini player muestra la última pista en pausa con la posición (± 5 s); la cola se restaura | (A) Maestro `stopApp` + `launchApp` |
| S-10 | Reiniciar el dispositivo | Igual que S-09; sin notificación huérfana | Manual |
| S-11 | Reproducir una canción descargada | Sin red: arranca < 500 ms; icono "descargado"; sin peticiones al CDN | (A) integración; manual modo avión |
| S-12 | Quedarse sin espacio de almacenamiento | La descarga falla con mensaje claro y limpia parciales; la reproducción en streaming sigue; "Liberar espacio" funciona | Manual (volumen lleno simulado) + unit del manejador |
| S-13 | Cambiar rápidamente entre canciones (20 taps en 10 s) | Sin crash, sin audio solapado, estado final coherente (última pista), ≤ 1 petición de URL por pista | (A) integración + Maestro |
| S-14 | Reproducir playlists extensas (≥ 500 pistas) | Cola carga < 1 s; scroll 60 fps; memoria estable; shuffle correcto | (A) unit `Queue` con 5 000 ítems; perf manual |
| S-15 | Recuperar una cola de reproducción tras actualización de la app | Migración del esquema SQLite preserva la cola | (A) migration tests |
| S-16 | Expirar la sesión durante la reproducción (401) | El audio **no se interrumpe**; el refresh es transparente; si falla, la app pasa a modo invitado sin perder la cola | (A) integración |
| S-17 | Audio focus transitorio (notificación con sonido, navegación GPS) | Ducking (bajar volumen) y recuperación | Manual |
| S-18 | Temporizador de apagado | Pausa exacta al cumplir y persiste la posición | (A) unit + manual |

---

## 8.4 Flujos E2E (Maestro)

| ID | Flujo | Pantallas |
|---|---|---|
| E2E-01 | Arranque en frío → Home con datos (o caché) | FT-UX-001/010 |
| E2E-02 | Buscar "adoración" → abrir resultado → reproducir | FT-UX-011/012/031 |
| E2E-03 | Álbum → tocar pista 3 → next → prev → seek → repeat → shuffle | FT-UX-021/031 |
| E2E-04 | Mini player visible al navegar por los 4 tabs; expandir y contraer | FT-UX-030 |
| E2E-05 | Cola: ver, reordenar, eliminar, limpiar | FT-UX-032 |
| E2E-06 | Favorito sin cuenta → aparece en Biblioteca → kill → persiste | FT-UX-022/041 |
| E2E-07 | Crear playlist, añadir 3 pistas, reproducir | FT-UX-042/043 |
| E2E-08 | Login → merge de biblioteca local → logout | FT-UX-003 |
| E2E-09 | Descargar álbum → modo avión → reproducir | FT-UX-044 |
| E2E-10 | Bloqueo de pantalla 2 min con audio | FT-UX-031 |
| E2E-11 | Kill durante reproducción → restaurar | S-09 |
| E2E-12 | Cambio de tema claro/oscuro y tamaño de texto grande sin recortes | FT-UX-051 |

---

## 8.5 Indicadores de rendimiento y objetivos

Dispositivo de referencia: Android gama media de 2022 (p. ej. 4 GB RAM) y iPhone de 2021. Medición en builds release.

| Indicador | Actual (app Flutter) | Objetivo nueva versión | Cómo se mide |
|---|---|---|---|
| Tiempo de inicio (cold start → Home interactiva) | No medible (no compila); por código: ≥ 2 s de splash artificial + red | **< 1,5 s** p50, < 2,5 s p95 | `react-native-performance` marks; Sentry App Start |
| Tiempo hasta primer audio (TTFA) desde tap | No medible; por código: incluye descarga completa del catálogo antes de `open()` | **< 1,0 s** p50 en Wi-Fi, < 2,0 s en 4G | Marca `play_tap` → evento `playing` del motor |
| Tiempo de cambio entre canciones | No medible; `next()` sin efecto | **< 300 ms** p50 con precarga, < 800 ms p95 | Evento `trackChanged` → `playing` |
| Frecuencia de buffering (rebuffer ratio) | No medible | **< 0,5 %** del tiempo de reproducción; < 1 evento/30 min en Wi-Fi | Eventos `buffering` / tiempo total |
| Consumo de memoria en reproducción (60 min, pantalla apagada) | No medible | **< 150 MB** Android, < 120 MB iOS; crecimiento < 10 % | Profiler |
| Consumo de batería (60 min streaming, pantalla apagada) | No medible | **< 4 %** por hora en dispositivo de referencia | Battery Historian / Energy Log |
| Tasa de errores de reproducción | No medible | **< 0,5 %** de inicios de pista con error; < 0,1 % sin recuperación | Eventos de error del motor a Sentry |
| Sesiones libres de crashes | No medible | **≥ 99,5 %** (beta), **≥ 99,8 %** (1.0) | Sentry |
| ANR (Android) | No medible | < 0,2 % de sesiones | Play Console vitals |
| FPS en listas largas | No medible | ≥ 55 fps p95 en scroll de 500 ítems | Flashlight |
| Tamaño de la app | APK con ≈ 37 MB de assets muertos (01 FT-DEBT-018) | **< 40 MB** descarga Android (AAB), < 50 MB iOS | Tiendas |
| Peticiones por reproducción | Por código: 2–3 POST completos al catálogo por play/pause | **≤ 1** petición (URL firmada) o 0 (URL pública en caché) | Logs del BFF |

---

## 8.6 Calidad de código y proceso

| Práctica | Detalle |
|---|---|
| TypeScript estricto | `strict: true`, `noUncheckedIndexedAccess`; sin `any` en dominio |
| Lint | ESLint (typescript-eslint, react-hooks, react-native-a11y, import boundaries entre features), Prettier |
| Revisión | PR obligatoria con CI verde; plantilla de PR con "escenarios de audio afectados" |
| Definición de Hecho | Tests del nivel adecuado; estados loading/empty/error; a11y labels; strings en i18n; sin `console.log` en producción (lint `no-console`), cf. FT-DEBT-017 |
| Observabilidad | Sentry con breadcrumbs del motor (estado, índice, error) sin PII; dashboards de KPIs de audio |
| Gates de release | Checklist §8.3 en 6 dispositivos; KPIs §8.5 dentro de objetivo en beta; 0 bugs P0/P1 abiertos |
| Calidad del BFF | Tests e2e con `supertest`; validación OpenAPI; carga básica (k6: 200 rps en `/v1/home`) |
