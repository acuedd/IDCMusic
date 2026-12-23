# 05 — Evaluación y selección de tecnologías

> Evaluación objetiva de seis alternativas para reconstruir FaithTunes. Las versiones y estados de mantenimiento se consultaron el **2026-12-22**; cada dato indica su fuente. Donde no se pudo verificar se dice "NO VERIFICADO". La experiencia del equipo (JavaScript/TypeScript, React, Next.js, Node.js, NestJS) pesa un 10 %, como pide el encargo, y se muestra un análisis de sensibilidad sin ese criterio para que la decisión no dependa solo de él.

---

## 5.0 Alternativas evaluadas

| # | Alternativa | Descripción concreta |
|---|---|---|
| T1 | **Tecnología actual** | Flutter 1.22 / Dart 2.10 sin null safety, `flutter_bloc` 6.x, `assets_audio_player`, toolchain Android 2019 (documento 01 §1.1) |
| T2 | **React Native + Expo** | Expo SDK 58 con **development build / CNG** (no Expo Go), Expo Router, módulos nativos vía config plugins; motor de audio nativo (react-native-track-player 4.x o expo-audio) |
| T3 | **React Native "bare"** | RN 0.89 sin Expo, módulos nativos gestionados a mano, Fastlane propio |
| T4 | **Flutter** (moderno) | Flutter 3.50 / Dart 3.14, riverpod 3.5, `just_audio` 0.10 + `audio_service` 0.18 |
| T5 | **Kotlin Multiplatform** | KMP + Compose Multiplatform 1.13 (iOS estable), Media3 y AVPlayer vía `expect/actual` |
| T6 | **Nativo** | Swift/SwiftUI + AVFoundation; Kotlin/Compose + Media3 (dos bases de código) |

Datos verificados (2026-12-22): Flutter 3.50 / Dart 3.14 ([docs.flutter.dev/release/whats-new](https://docs.flutter.dev/release/whats-new)); React Native 0.89.1 ([npm](https://registry.npmjs.org/react-native/latest)), New Architecture por defecto desde 0.76 ([reactnative.dev](https://reactnative.dev/architecture/landing-page)); Expo SDK 58 ([npm expo 58.1.5](https://registry.npmjs.org/expo/latest)); Compose Multiplatform 1.13.0, 2026-12-01 ([GitHub releases](https://github.com/JetBrains/compose-multiplatform/releases)); Media3 1.11.2, 2026-12-21 ([developer.android.com](https://developer.android.com/jetpack/androidx/releases/media3)); Google Play exige targetSdk 36 desde 2026-08-31 ([developer.android.com](https://developer.android.com/google/play/requirements/target-sdk)).

---

## 5.1 Matriz de evaluación

Puntuación 1–10 por criterio. Justificación debajo de la tabla.

| Criterio | Peso | T1 Actual | T2 RN+Expo | T3 RN bare | T4 Flutter | T5 KMP | T6 Nativo |
|---|---:|---:|---:|---:|---:|---:|---:|
| Rendimiento y capacidades de audio | 20 % | 3 | 7 | 7 | 8 | 8 | 10 |
| Reproducción en segundo plano | 15 % | 2 | 7 | 7 | 8 | 8 | 10 |
| Integración con APIs nativas | 10 % | 4 | 7 | 8 | 7 | 9 | 10 |
| Mantenibilidad | 10 % | 2 | 8 | 7 | 8 | 7 | 6 |
| Velocidad de desarrollo | 10 % | 3 | 9 | 7 | 8 | 5 | 3 |
| Experiencia del equipo | 10 % | 4 | 10 | 9 | 5 | 3 | 2 |
| Ecosistema y soporte | 5 % | 2 | 8 | 8 | 8 | 6 | 9 |
| Experiencia de usuario | 5 % | 3 | 7 | 7 | 8 | 7 | 9 |
| Escalabilidad | 5 % | 2 | 8 | 8 | 8 | 7 | 7 |
| Soporte offline | 5 % | 1 | 7 | 7 | 8 | 7 | 9 |
| Costos de desarrollo y mantenimiento | 5 % | 3 | 8 | 6 | 7 | 5 | 3 |
| **Total ponderado** | 100 % | **2,75** | **7,75** | **7,35** | **7,55** | **6,80** | **7,45** |

Cálculo (ejemplo T2): 7·0,20 + 7·0,15 + 7·0,10 + 8·0,10 + 9·0,10 + 10·0,10 + 8·0,05 + 7·0,05 + 8·0,05 + 7·0,05 + 8·0,05 = 7,75.

### Justificación de las calificaciones

**Audio (20 %).** T6 obtiene 10: AVFoundation y Media3/ExoPlayer son los motores que todos los demás envuelven; gapless, crossfade, caché y DRM sin intermediarios. T4 y T5 obtienen 8: `just_audio` declara gapless (playlists, `setAudioSources`) y usa ExoPlayer/AVPlayer; crossfade no está documentado ([pub.dev/just_audio](https://pub.dev/packages/just_audio)); KMP usa los motores nativos directamente pero sin librería multiplataforma madura (NO VERIFICADO que exista una). T2/T3 obtienen 7: `react-native-track-player` 4.1.2 ofrece cola nativa, buffering previo "gapless-like" y Android Auto, pero no gapless real ni crossfade ([GitHub](https://github.com/doublesymmetry/react-native-track-player)); `expo-audio` (SDK 58) ofrece background y lock screen pero gestión de cola en JS ([docs.expo.dev](https://docs.expo.dev/versions/latest/sdk/audio/)). T1 obtiene 3: una pista, sin cola, librería sin release desde 2023-08-30 ([pub.dev](https://pub.dev/packages/assets_audio_player)).

**Segundo plano (15 %).** T6 10 (control total de `MPNowPlayingInfoCenter` y `MediaSessionService`). T4/T5 8: `audio_service` 0.18.19 cubre media session, notificación, Android Auto; requiere configuración cuidada. T2/T3 7: RNTP lo resuelve en nativo; expo-audio requiere `setActiveForLockScreen`, y sin lock screen iOS corta a ~3 min (documentado). T1 2: sin `UIBackgroundModes` ni servicio.

**APIs nativas (10 %).** T6 10, T5 9 (Kotlin/Swift directo), T3 8 (módulos propios sin restricción), T2 7 (config plugins y Expo Modules API; cualquier módulo nativo es posible pero añade un paso de prebuild), T4 7 (platform channels / FFI), T1 4.

**Mantenibilidad (10 %).** T2 y T4 8: tipado fuerte, ecosistemas con lint/test maduros, una sola base. T3 7 (más configuración nativa manual que degrada con el tiempo). T5 7 (dos capas de UI o Compose MP aún joven en iOS). T6 6 (dos bases, doble de regresiones). T1 2.

**Velocidad (10 %).** T2 9 (Expo Router, EAS, hot reload, librerías listas). T4 8. T3 7. T5 5 (tooling iOS inmaduro, `expect/actual` para audio). T6 3 (todo por duplicado). T1 3 (hay que migrar antes de avanzar).

**Experiencia del equipo (10 %).** El desarrollador principal domina TS/React/Node/NestJS: T2 10, T3 9. T4 5: ya construyó esta app en Flutter, así que no parte de cero, pero sin Dart 3/riverpod/null safety. T1 4. T5 3 (Kotlin sin experiencia declarada; Swift no). T6 2.

**Ecosistema (5 %).** T6 9, T2/T3/T4 8, T5 6, T1 2.

**UX (5 %).** T6 9 (componentes del sistema), T4 8 (render propio consistente, 120 Hz), T2/T3/T5 7, T1 3.

**Escalabilidad (5 %).** T2/T3/T4 8, T5/T6 7 (más coste por feature), T1 2.

**Offline (5 %).** T6 9, T4 8 (drift/isar, `just_audio` con `LockCachingAudioSource`), T2/T3 7 (expo-file-system / `react-native-background-downloader`, SQLite vía expo-sqlite u op-sqlite; sin caché de audio integrada en el motor), T5 7, T1 1.

**Costos (5 %).** T2 8 (un equipo, EAS incluido con cuota), T4 7, T3 6, T5 5, T6 3, T1 3.

### Análisis de sensibilidad

| Escenario | T2 RN+Expo | T4 Flutter | T6 Nativo | Lectura |
|---|---:|---:|---:|---|
| Pesos del encargo (arriba) | **7,75** | 7,55 | 7,45 | T2 gana por 0,20 |
| Sin "experiencia del equipo" (su 10 % repartido proporcionalmente) | 7,50 | 7,83 | **8,06** | Sin el criterio de equipo, Nativo y Flutter superan a RN. La ventaja de T2 proviene exclusivamente de la experiencia del equipo |
| Audio + background al 50 % (resto proporcional) | 7,58 | 7,65 | **8,04** | Si el audio pesara la mitad de la nota, Nativo gana; RN y Flutter quedan empatados |

**Conclusión de la matriz:** las tres primeras opciones están a menos de 0,3 puntos. RN+Expo es la mejor **para este equipo**; Flutter es técnicamente un poco superior en audio y offline; Nativo es el techo técnico a un coste que un equipo de una persona no puede pagar. No se manipulan los pesos: se recomienda T2 con una **prueba de concepto de audio como condición** (§5.4).

---

## 5.2 Evaluación especializada en audio

| Capacidad | React Native (T2/T3) | Flutter (T4) | KMP (T5) | Nativo (T6) |
|---|---|---|---|---|
| Reproducción / streaming | `react-native-track-player` 4.1.2 (Apache-2.0; **V5+ con licencia comercial**, [README](https://github.com/doublesymmetry/react-native-track-player)); `expo-audio` SDK 58; `react-native-video` 6.20 como fallback | `just_audio` 0.10.6 (2026-06-29), ExoPlayer/AVPlayer | Media3 1.11.2 + AVPlayer vía `expect/actual`; sin librería KMP madura (NO VERIFICADO) | AVFoundation, Media3 |
| Background | RNTP: servicio nativo; expo-audio: `shouldPlayInBackground` + plugin `enableBackgroundPlayback` | `audio_service` 0.18.19 / `just_audio_background` (versión NO VERIFICADA) | Nativo por plataforma | Nativo |
| Media session / lock screen | RNTP sí; expo-audio `setActiveForLockScreen` | `audio_service` | `MediaSession` / `MPNowPlayingInfoCenter` | ídem |
| Descargas | `expo-file-system` (SDK 58), `react-native-background-downloader` (NO VERIFICADO) | `background_downloader` (NO VERIFICADO), `flutter_downloader` | WorkManager / URLSession | ídem |
| Almacenamiento local | `expo-sqlite` 58.0.20, `op-sqlite` 19.0.8, WatermelonDB 0.28.0, `react-native-mmkv` 4.3.2 (todos MIT) | drift / isar (versión NO VERIFICADA) | SQLDelight | Room / CoreData |
| Bluetooth (controles AVRCP) | Vía media session (RNTP, expo-audio) | Vía `audio_service` | Nativo | Nativo |
| Android Auto | RNTP: soportado según README; expo-audio: NO VERIFICADO | `audio_service` soporta MediaBrowserService (NO VERIFICADO en esta consulta) | Nativo | Nativo |
| Apple CarPlay | RNTP: no mencionado en README; requiere entitlement de Apple (aprobación) en cualquier stack | Paquetes comunitarios; entitlement necesario | Nativo + entitlement | Nativo + entitlement |
| AirPlay | Automático con AVPlayer en iOS en todos los stacks; selector `AVRoutePickerView` requiere módulo nativo en RN/Flutter | ídem | Nativo | Nativo |
| Chromecast | `react-native-google-cast` (NO VERIFICADO) | `flutter_cast`/comunitarios (NO VERIFICADO) | SDK Cast nativo | SDK Cast |
| Gapless | RNTP: "gapless-like" (no garantizado); expo-audio: no | `just_audio`: sí (playlists) | Media3: sí; AVQueuePlayer: aproximado | Sí |
| Crossfade | No documentado en RNTP ni expo-audio; requiere dos players y módulo propio | No documentado en `just_audio` | Implementable | Implementable |

**Riesgos de licenciamiento y mantenimiento:** (1) RNTP V5+ comercial: fijar 4.x (Apache-2.0) y aislarlo tras una interfaz para poder cambiar a expo-audio; (2) `assets_audio_player` sin releases desde 2023: descartado; (3) CarPlay y Android Auto requieren permisos/aprobación de Apple y Google independientemente del stack; (4) `expo-av` no aparece como deprecado en la documentación consultada de SDK 58, pero `expo-audio` es la API actual; se evita `expo-av`.

---

## 5.3 Stack tecnológico recomendado (T2: React Native + Expo)

Versiones verificadas el 2026-12-22 vía registro npm (`/latest`) salvo indicación; las fechas de release no se verificaron. Donde la versión no pudo verificarse se indica.

| Área | Dependencia | Versión | Propósito | Ventajas | Desventajas / riesgos | Alternativas | Razón de selección |
|---|---|---|---|---|---|---|---|
| Framework | `expo` (SDK 58) + `react-native` 0.89 | 58.1.5 / 0.89.1 | Base de la app, development builds, config plugins | Prebuild reproducible, EAS, New Architecture por defecto | Dependencia del ciclo de SDK de Expo (≈2/año) | RN bare | Velocidad y mantenibilidad con acceso nativo completo |
| Lenguaje | TypeScript | 5.x (NO VERIFICADO) | Tipado estricto | Experiencia del equipo | — | — | — |
| Navegación | `expo-router` | 58.1.2 | Rutas por archivos, deep links, tabs | Deep links gratis, modales nativos | Convenciones propias | React Navigation directo | Integración con Expo |
| Estado local/global | `zustand` | 5.1.1 | Estado de UI y del reproductor (espejo del motor) | Simple, sin boilerplate, selectores | Sin devtools tan ricos como Redux | Jotai, Redux Toolkit | Suficiente para el tamaño del dominio |
| Server state | `@tanstack/react-query` | 5.108.9 | Caché, reintentos, invalidación, offline persist | Estándar de facto | Curva de conceptos (staleTime, etc.) | SWR, RTK Query | Caché declarativa y persistencia |
| Cliente HTTP | `ky` | 2.3.0 | Fetch con hooks, reintentos y timeouts | Pequeño, basado en fetch | Menos conocido que axios | `axios` 1.23.0 | Ligero; axios válido si el equipo lo prefiere |
| Generación de cliente | `orval` | 8.55.0 | Genera hooks de React Query desde OpenAPI del BFF | Contrato único, tipos y mocks (MSW) | Requiere OpenAPI de calidad | `openapi-typescript` 7.13.0 + fetch manual | Hooks listos para React Query |
| Motor de audio | `react-native-track-player` | 4.1.2 (Apache-2.0) | Cola nativa, background, lock screen, Android Auto | Maduro, servicio nativo | V5 comercial; gapless no garantizado; CarPlay no documentado | `expo-audio` 58 (lock screen vía API; cola en JS) | Cola y media session en nativo; aislado tras `AudioEngine` para poder cambiar |
| Base de datos local | `expo-sqlite` | 58.0.20 | Biblioteca, cola persistida, historial, metadatos offline | Integrado en Expo, SQLite real | ORM aparte (Drizzle) | `@op-engineering/op-sqlite` 19.0.8, WatermelonDB 0.28.0 | Simplicidad; op-sqlite si el rendimiento lo exige |
| KV rápido | `react-native-mmkv` | 4.3.2 | Preferencias, flags, persist de zustand/react-query | Muy rápido, síncrono | Módulo nativo (ok con dev build) | AsyncStorage | Rendimiento |
| Almacenamiento seguro | `expo-secure-store` | 58.0.4 | Tokens de sesión | Keychain / Keystore | Límite de tamaño por clave | react-native-keychain | Integrado |
| Descargas | `expo-file-system` (SDK 58) | NO VERIFICADO | Descarga resumible y gestión de archivos | Integrado | Descargas en background largas pueden requerir módulo | `react-native-background-downloader` | Suficiente para MVP de descargas |
| Animaciones | `react-native-reanimated` | 4.8.1 | Transición mini↔full player, gestos | UI thread, worklets | Complejidad | Moti (sobre reanimated) | Estándar |
| Gestos | `react-native-gesture-handler` | NO VERIFICADO | Swipe, drag de cola | — | — | — | Par de reanimated |
| UI / estilos | `react-native-unistyles` | 3.9.1 | Tokens, temas claro/oscuro, breakpoints | Tipado, sin runtime pesado | Menos componentes listos | `tamagui` 3.3.3, `nativewind` 4.2.7 | Control total del design system (§03) |
| Listas | `@shopify/flash-list` | NO VERIFICADO | Listas largas de pistas | Rendimiento | — | FlatList | Catálogo y cola |
| Formularios / validación | `react-hook-form` + `zod` | 7.94.0 / 4.6.7 | Auth, crear playlist | Tipado end-to-end | — | Formik + yup | Estándar TS |
| i18n | `i18next` + `react-i18next` | 27.2.16 / NO VERIFICADO | Español base, inglés después | Maduro | — | Lingui | Elimina textos hardcodeados (FT-DEBT-016) |
| Testing unit/componentes | Jest + `@testing-library/react-native` | NO VERIFICADO | Dominio, hooks, componentes | — | — | Vitest (experimental en RN) | Estándar |
| E2E | Maestro | NO VERIFICADO (Apache-2.0; repo activo con 16,8k estrellas) | Flujos críticos en dispositivo | YAML simple, estable | Menos control que Detox | Detox (NO VERIFICADO) | Rapidez de autoría |
| Monitoreo / crashes | `@sentry/react-native` | 8.40.2 | Crashes, rendimiento, breadcrumbs de audio | Source maps vía EAS | Coste por volumen | `@react-native-firebase/crashlytics` 27.2.0 | Un solo proveedor para errores y performance |
| Analytics | PostHog o Firebase Analytics | NO VERIFICADO | Eventos de producto | — | Privacidad (ver 04 §4.6) | — | Decisión en FT-Q-014 |
| CI/CD | GitHub Actions + EAS Build / EAS Submit | — | Builds, pruebas, firma | Sin Mac local para iOS | Cuota EAS | Fastlane + runners macOS | Menor mantenimiento |
| Distribución | EAS Submit (TestFlight, Play Internal) + EAS Update (OTA para JS) | — | Betas y hotfixes | — | OTA solo JS; respetar políticas de tiendas | Fastlane | — |
| Backend / BFF | NestJS + OpenAPI (`@nestjs/swagger`), PostgreSQL, object storage S3-compatible | NO VERIFICADO | API v1, adaptador del legado, media | Experiencia del equipo | Infraestructura a pagar | Supabase, Strapi | Contrato OpenAPI para orval |

Compatibilidad entre dependencias: todas las versiones listadas son compatibles con Expo SDK 58 / RN 0.89 con New Architecture; RNTP 4.x requiere development build (no Expo Go). Reanimated 4 exige New Architecture, que está activa por defecto.

### Stack alternativo (T4 Flutter), por si la PoC descarta RN

Flutter 3.50 / Dart 3.14 · `riverpod` 3.5.0 · `go_router` (NO VERIFICADO) · `dio` (NO VERIFICADO) · `just_audio` 0.10.6 + `audio_service` 0.18.19 · `drift` (NO VERIFICADO) · `flutter_secure_storage` (NO VERIFICADO) · `freezed` (NO VERIFICADO) · generador OpenAPI Dart (NO VERIFICADO) · `patrol` / `integration_test` (NO VERIFICADO) · Sentry Flutter · Codemagic o GitHub Actions.

---

## 5.4 Recomendación final

- **¿Cuál tecnología?** React Native con Expo (development builds, SDK 58), TypeScript, Expo Router, React Query + orval sobre un BFF NestJS con OpenAPI, motor de audio `react-native-track-player` 4.x aislado tras una interfaz `AudioEngine`.
- **¿Por qué es adecuada para FaithTunes?** El producto es una app de catálogo + reproductor con biblioteca personal: la UI es convencional (listas, portadas, sheets) y el motor de audio es un componente nativo encapsulado que RN cubre con RNTP. El equipo entrega más rápido y mantiene mejor en TS, y el mismo lenguaje sirve para el BFF.
- **¿Por qué cambiar la tecnología actual?** El código Flutter 1.x no compila, no es publicable (targetSdk 28, firma debug), su motor no tiene cola ni background en iOS, y su librería de audio no se mantiene. Migrarlo a Flutter 3 equivale a reescribir; si se reescribe, conviene hacerlo en el stack donde el equipo es más productivo.
- **Ventajas concretas:** un lenguaje para móvil y backend; cliente API generado desde el contrato; EAS elimina la necesidad de Mac para CI; OTA para correcciones de UI; ecosistema de pruebas conocido.
- **Capacidades que podríamos perder (respecto a Flutter/Nativo):** gapless garantizado y crossfade (RNTP no los documenta), caché de audio integrada en el motor, render 100 % consistente entre plataformas, mayor control sobre AirPlay/CarPlay sin módulos propios.
- **Dificultades previsibles:** afinar background/lock screen en ambas plataformas; comportamiento de la cola al matar la app en Android; tamaño del bundle y arranque (mitigar con Hermes y lazy routes); políticas de Apple sobre audio en background (requiere `UIBackgroundModes: audio` y uso real).
- **Dependencias de mayor riesgo:** `react-native-track-player` (licencia V5, ritmo de mantenimiento de 4.x); `expo-audio` como plan B (cola en JS); cualquier módulo de Cast/CarPlay (comunitarios).
- **Costos adicionales:** cuenta Apple Developer (99 USD/año) y Google Play (25 USD una vez); EAS (plan según volumen de builds); Sentry (plan gratuito inicial); infraestructura del BFF y almacenamiento de audio (CDN).
- **Segunda opción:** Flutter 3.x con `just_audio` + `audio_service` + riverpod. Es la mejor opción técnica en audio/offline; el equipo tiene experiencia previa en Flutter 1.x que reduce la curva.
- **¿Cuándo cambiaría la recomendación?** (a) Si la PoC de audio en RN falla en cualquier criterio de salida (abajo); (b) si gapless real o crossfade se declaran requisitos del MVP; (c) si se incorpora un desarrollador móvil con experiencia Flutter/nativa y el principal se dedica al BFF; (d) si CarPlay/Android Auto pasan a ser prioridad P0.

### Prueba de concepto técnica (Fase 0, 5–8 días)

| # | Objetivo | Criterio de salida (medible) |
|---|---|---|
| PoC-01 | Streaming de una pista MP3 remota con RNTP en dev build (iOS + Android) | Inicio de audio < 1,5 s en Wi-Fi; sin crash en 30 min de reproducción continua |
| PoC-02 | Cola de 20 pistas: next/prev/seek/shuffle/repeat | Cambio de pista < 500 ms; estado de UI sincronizado con el motor en 100 % de los cambios |
| PoC-03 | Background + lock screen + Bluetooth | Audio continúa 30 min con pantalla bloqueada en iOS y Android; controles de lock screen y auriculares BT funcionan; al recibir llamada pausa y reanuda |
| PoC-04 | Persistencia y recuperación | Tras matar la app y reabrir, la cola y posición se restauran en < 1 s |
| PoC-05 | Descarga y reproducción offline | Descargar 3 pistas, modo avión, reproducir; cambio Wi-Fi↔datos sin corte |
| PoC-06 | Expiración de URL (si se usan URLs firmadas) | El motor pide una URL nueva al fallar y reanuda en la misma posición |
| PoC-07 | Contrato con backend | El BFF en NestJS expone `/v1/songs` y `/v1/albums` desde un volcado del catálogo (o fixtures) y orval genera el cliente sin edición manual |
| PoC-08 | Plan B | Repetir PoC-01/03 con `expo-audio`; documentar diferencias |

Si PoC-01 a PoC-04 fallan tras dos iteraciones, se activa la segunda opción (Flutter) y se repiten las mismas pruebas con `just_audio` + `audio_service`.
