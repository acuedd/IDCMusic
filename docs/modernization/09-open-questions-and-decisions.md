# 09 — Preguntas abiertas y decisiones

> Centraliza lo que debe decidirse antes o durante la reconstrucción. Prioridad: **Alta** (decidir en Fase 0), **Media** (antes de Fase 2/3), **Baja**. "Bloquea" indica si impide empezar la implementación.

---

## 9.1 Preguntas abiertas

| ID | Pregunta | Motivo (evidencia) | Impacto | Opciones | Recomendación | Prioridad | ¿Bloquea? |
|---|---|---|---|---|---|---|---|
| FT-Q-001 | ¿Quién es el público objetivo de FaithTunes: congregaciones de la Iglesia de Cristo en Guatemala, público cristiano hispanohablante amplio, o global? | El código apunta a Guatemala (`/gt/` en enlaces de tiendas, "Iglesia de Cristo GT", número local) | Define idioma(s), contenido, tiendas, marketing | (a) Nicho GT; (b) Hispanohablante; (c) Global bilingüe | **(b)** con español como idioma base e inglés en Fase 5 | Alta | No |
| FT-Q-002 | ¿FaithTunes es una marca nueva o la evolución de "IDC Music"? ¿Se mantiene la vinculación con la Iglesia de Cristo? | Nombre de paquete `church_of_christ`, agradecimientos a IDC GT | Identidad visual, tono, contenido permitido (solo a capela?) | (a) Rebranding total; (b) "FaithTunes by IDC" | **(a)** marca propia con sección "Sobre nosotros" | Alta | No |
| FT-Q-003 | ¿Existe una app publicada en App Store (`id1482988461`) / Play (`gt.com.acuedd.idcmusic`) con usuarios activos? ¿Se dispone de la cuenta y de la clave de firma? | `url.dart:17-18`; release firmado con clave debug (`build.gradle:63`) | Decide si FaithTunes es actualización o app nueva (06 §6.4) | (a) Actualizar misma ficha; (b) App nueva y retirar la antigua | **(b)** salvo que haya > 1 000 instalaciones activas verificables | Alta | No |
| FT-Q-004 | ¿Plataformas: iOS y Android desde el día 1? ¿Tablets? ¿Web (Expo web) para escuchar en escritorio? | Repo solo móvil | Alcance, DS responsive | (a) iOS+Android; (b) + tablet; (c) + web | **(a)** en MVP, **(b)** Fase 5, web evaluar | Media | No |
| FT-Q-005 | ¿Sigue existiendo el backend en `idcrom.homelandplanet.com`? ¿Hay acceso al código PHP, a la base de datos y a los archivos de audio? | Certificado de otro dominio e interstitial anti-bot (02 §2.4) | Sin catálogo no hay producto; define Fase 0 | (a) Recuperar servidor; (b) Volcado y migrar al BFF; (c) Reconstruir catálogo desde fuentes | **(b)**; si imposible, (c) | **Alta** | **Sí** (para Fase 1) |
| FT-Q-006 | ¿Propiedad y derechos del catálogo: quién es el titular de las grabaciones y letras? ¿Licencia para streaming público? | No hay información en el repo | Legal; define si las URLs deben firmarse y si hay descargas | (a) Catálogo propio/comunitario con permiso escrito; (b) Licencias por obra | **(a)** con contrato de cesión por artista | **Alta** | **Sí** (para publicación) |
| FT-Q-007 | ¿Se permiten descargas offline? ¿Deben protegerse (cifrado, expiración)? | Pestaña "Descargas" vacía en la app actual | Fase 4; complejidad del motor | (a) Sin descargas; (b) Descargas sin DRM; (c) Descargas cifradas con expiración | **(b)** si los titulares lo autorizan; (c) si no | Media | No |
| FT-Q-008 | ¿Modelo de monetización: gratuita, donaciones, suscripción, patrocinio? | Diálogo "Conviértete en sponsor" vía WhatsApp | Afecta auth, pagos (IAP), políticas de tiendas | (a) Gratuita con donaciones externas; (b) Suscripción IAP; (c) Patrocinio institucional | **(a)** en 1.0; evaluar (b) en Fase 5 | Media | No |
| FT-Q-009 | ¿Se necesita autenticación? ¿Para qué funciones? | `token_user` nunca escrito; login abandonado | Fase 3, backend auth, requisitos Apple | (a) Sin cuentas (biblioteca local); (b) Cuenta opcional para sync; (c) Cuenta obligatoria | **(b)** | Media | No (Fase 3) |
| FT-Q-010 | ¿Qué motor de audio tras la PoC: `react-native-track-player` 4.x o `expo-audio`? | Licencia comercial de RNTP V5; cola en JS en expo-audio (05 §5.2) | Arquitectura del reproductor | (a) RNTP 4.x; (b) expo-audio; (c) módulo propio | **(a)** con interfaz `AudioEngine` para poder cambiar | Alta | Sí (para Fase 1) |
| FT-Q-011 | ¿Habrá contenido exclusivo o editorial (playlists curadas, devocionales)? ¿Quién lo cura? | Propuesta 03 §3.5 | Back-office en el BFF; recursos humanos | (a) Sin editorial; (b) Editorial manual; (c) Algorítmico | **(b)** desde Fase 3 con un panel simple | Baja | No |
| FT-Q-012 | ¿Soporte para música local del dispositivo? | No existe hoy | Alcance | (a) No; (b) Sí | **(a)** | Baja | No |
| FT-Q-013 | ¿Integraciones externas: Android Auto, CarPlay, Chromecast, AirPlay, wearables? | Ninguna hoy | Fase 5; aprobaciones de Apple/Google | Priorizar Android Auto y CarPlay (uso en vehículo para música de culto) | Fase 5 | Baja | No |
| FT-Q-014 | ¿Analítica y privacidad: qué se recoge, con qué proveedor, opt-in? | Ninguna hoy | Políticas de tiendas, GDPR/LOPD si hay usuarios UE | (a) Sin analítica; (b) Opt-in con PostHog/Firebase | **(b)** | Media | No |
| FT-Q-015 | ¿Presupuesto de infraestructura mensual (BFF, base de datos, almacenamiento + CDN de audio, Sentry, EAS)? | No documentado | Elección de proveedores | Estimación inicial: 30–80 USD/mes para < 10k usuarios | Fijar tope | Media | No |
| FT-Q-016 | ¿Disponibilidad del equipo: un desarrollador a tiempo completo o parcial? ¿Diseñador? ¿QA? | — | Plan de 06 §6.5 (S vs. E) | — | Decidir antes de comprometer fechas | Alta | No |
| FT-Q-017 | ¿Fecha objetivo de lanzamiento o evento (p. ej. congreso, campaña)? | — | Alcance del MVP | — | Fijar hito de beta cerrada | Media | No |
| FT-Q-018 | ¿Se conservan los identificadores de canciones/colecciones del catálogo actual? | `id_resource`, `id` en modelos | Trazabilidad | Sí como `legacyId` | Sí | Baja | No |
| FT-Q-019 | ¿Formato y calidad de los archivos de audio actuales (bitrate, códec)? ¿Se transcodifican a AAC/Opus con dos calidades? | `sourcetype` sin datos | Ajuste de calidad, consumo de datos | (a) Mantener MP3 único; (b) Transcodificar a 2 calidades | **(b)** en Fase 4 | Media | No |
| FT-Q-020 | ¿Repositorio público (MIT, como el actual) o privado? | `LICENSE` MIT | Comunidad vs. control | — | Privado hasta 1.0; evaluar abrir | Baja | No |
| FT-Q-021 | ¿Letras: existen en alguna fuente? ¿Derechos? | No en el modelo | Fases 4–5 | — | Recopilar con los artistas al firmar cesión | Baja | No |
| FT-Q-022 | ¿Notificaciones push: para qué casos (nuevos lanzamientos, devocional diario)? | Provider vacío | Fase 5 | — | Solo opt-in, frecuencia ≤ 1/semana | Baja | No |

Bloqueantes reales: **FT-Q-005** (catálogo/backend) y **FT-Q-006** (derechos) para publicar; **FT-Q-010** se resuelve con la PoC de Fase 0.

---

## 9.2 Architecture Decision Records propuestos

Formato: Contexto → Decisión → Consecuencias → Estado.

### ADR-001 — Reconstruir en lugar de migrar la app Flutter
- **Contexto:** la base Flutter 1.x no compila (dependencias no declaradas), no es publicable (targetSdk 28, firma debug, iOS 8), su motor de audio carece de cola y background iOS, y 13 de 32 funcionalidades son stubs o placeholders (01 §1.3, §1.7).
- **Decisión:** reconstrucción completa con documentación como puente (documentos 01–03), sin portar código Dart.
- **Consecuencias:** se pierde el historial de código (sin valor operativo); se gana una base moderna. Coste de reconstrucción ≈ 10–12 semanas (solo) hasta MVP.
- **Estado:** Propuesto.

### ADR-002 — React Native + Expo (development builds) como plataforma móvil
- **Contexto:** matriz 05 §5.1: RN+Expo 7,75 vs. Flutter 7,55 vs. Nativo 7,45; la ventaja proviene de la experiencia del equipo (TS/React/Node). Sin ese criterio, Flutter y Nativo puntúan más alto.
- **Decisión:** RN + Expo SDK 58 con prebuild/CNG; **condicionado** a superar la PoC de audio (05 §5.4). Plan B: Flutter 3 + just_audio + audio_service.
- **Consecuencias:** un lenguaje para app y BFF; dependencia de RNTP/expo-audio para audio; posibles límites en gapless/crossfade.
- **Estado:** Propuesto (decisión final tras Fase 0).

### ADR-003 — BFF en NestJS con OpenAPI como única API de la app
- **Contexto:** el backend actual es un `webservice.php` multi-operación, form-urlencoded, sin TLS válido ni paginación (02 §2.4). Se necesitan entidades nuevas (artistas, tags, biblioteca).
- **Decisión:** la app solo habla con `/v1` del BFF; el legado, si se recupera, se integra como adaptador dentro del BFF; cliente móvil generado con orval.
- **Consecuencias:** infraestructura propia; contrato único; posibilidad de evolucionar el almacenamiento sin tocar la app.
- **Estado:** Propuesto.

### ADR-004 — Motor de audio aislado tras el puerto `AudioEngine`, con `react-native-track-player` 4.x como primera implementación
- **Contexto:** RNTP V5+ pasa a licencia comercial; expo-audio es la alternativa mantenida por Expo pero con cola en JS (05 §5.2).
- **Decisión:** dominio `Queue` en TS puro; adaptador `TrackPlayerEngine`; versión fijada a 4.x (Apache-2.0); `FakeAudioEngine` para tests.
- **Consecuencias:** cambiar de motor cuesta un adaptador, no una reescritura; shuffle en dominio, repeat-track en motor.
- **Estado:** Propuesto.

### ADR-005 — Fuente de verdad del estado de reproducción = eventos del motor
- **Contexto:** la app actual pasa `isPlaying=false` fijo a la UI y re-descarga el catálogo en cada evento (01 §1.5).
- **Decisión:** `PlaybackStore` se alimenta exclusivamente de eventos del motor; la UI nunca infiere estado; persistencia de cola/posición cada 5 s y en transiciones.
- **Consecuencias:** UI siempre coherente con lock screen y Bluetooth; recuperación de sesión fiable.
- **Estado:** Propuesto.

### ADR-006 — Biblioteca offline-first con sincronización opcional
- **Contexto:** favoritos/playlists/historial no existen; se quiere escucha sin cuenta (03 §3.2.1).
- **Decisión:** SQLite local es la fuente primaria; con sesión, `outbox` de operaciones y merge por `updatedAt` (playlists por operaciones).
- **Consecuencias:** funciona sin red y sin cuenta; complejidad de merge acotada al módulo `library`.
- **Estado:** Propuesto.

### ADR-007 — Estado: Zustand (cliente) + React Query (servidor) + MMKV/SQLite (persistencia)
- **Contexto:** los 6 blocs globales actuales duplican lógica de fetch (01 FT-DEBT-011).
- **Decisión:** separar estado de servidor (React Query, caché y reintentos) del estado de cliente (Zustand, reproductor y ajustes); sin Redux.
- **Consecuencias:** menos código; caché declarativa; persistencia de queries para arranque offline.
- **Estado:** Propuesto.

### ADR-008 — Monorepo nuevo `faithtunes/` (app + BFF + contrato) y archivo del repo legado
- **Contexto:** 06 §6.3.
- **Decisión:** pnpm workspaces + Turborepo; repo `IDCMusic` etiquetado `legacy-flutter-final` y archivado.
- **Consecuencias:** cambios atómicos app↔contrato↔BFF; historial limpio.
- **Estado:** Propuesto.

### ADR-009 — Publicar FaithTunes como app nueva (nuevos identificadores)
- **Contexto:** release actual firmado con clave debug; enlaces de tienda inconsistentes; sin evidencia de base instalada (06 §6.4).
- **Decisión:** `com.faithtunes.app` (o el dominio que se registre) en ambas tiendas; retirar la app antigua tras 90 días de aviso, si existe.
- **Consecuencias:** sin migración de preferencias (aceptable); marca limpia.
- **Estado:** Propuesto; depende de FT-Q-003.

### ADR-010 — Design system propio con tokens (Unistyles), dark por defecto, sin selector de acentos
- **Contexto:** 19 acentos arbitrarios y Lato en un solo peso (03 §3.1, §3.4); `textScaleFactor` fijo rompe accesibilidad.
- **Decisión:** tokens de 03 §3.4; temas claro/oscuro/sistema; texto dinámico respetado; componentes en `shared/ui` con Storybook.
- **Consecuencias:** coherencia visual; accesibilidad AA; menos opciones para el usuario (por diseño).
- **Estado:** Propuesto.
