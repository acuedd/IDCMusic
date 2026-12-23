# 03 — Propuesta de experiencia de usuario y pantallas

> Perspectiva: Senior Product Designer especializado en apps de música. Referencias de patrones: Spotify (mini player persistente, biblioteca unificada), Apple Music (jerarquía tipográfica y portadas grandes), YouTube Music (chips de estado de ánimo en Home), Deezer (Flow / mezcla personal), TIDAL (foco en calidad de audio). FaithTunes toma los patrones, no la identidad.
>
> Separación explícita: §3.1 describe lo que **existe**; §3.2–3.5 es **propuesta** y no se convierte automáticamente en alcance del MVP (la priorización vive en el documento 07).

---

## 3.1 Auditoría de las pantallas actuales

Rutas relativas a `IDCMusic/idcmusic/lib/`. IDs de pantalla heredados del documento 01 §1.4.1.

| ID | Pantalla | Objetivo | Funcionalidades | Componentes | Acciones | Problemas de usabilidad | Problemas de accesibilidad | Oportunidades | Dependencias de datos |
|---|---|---|---|---|---|---|---|---|---|
| FT-SCR-001 | Splash | Marca + espera | FT-FUNC-001 | Texto "IDC Music", "Para ti", `ic_splash.png`, botón "Skip" (`splash_page.dart:41-58`) | Skip / espera 2 s | Espera artificial sin precarga; bloquea "atrás" (`:31-32`); botón "Skip" en inglés | Sin `Semantics`; texto fijo | Splash nativo del SO (<1 s) y precarga del catálogo | Ninguna |
| FT-SCR-002 | MainScreen | Decidir raíz | FT-FUNC-028 (abandonada) | `Container()` vacío mientras lee prefs (`main_screen.dart:27`) | — | Pantalla en blanco intermedia | — | Eliminar; resolver en el router | `logged` (sin uso) |
| FT-SCR-003 | TabNavigator | Navegación principal | FT-FUNC-002 | `BubbleBottomBar` 4 tabs, `PageView` sin swipe (`tab_navigator.dart:33-131`) | Cambiar de tab | 2 de 4 tabs vacíos; etiqueta "Online" poco clara; barra de color de acento llamativa | Iconos de 25 px fijos; sin etiquetas semánticas | Tabs Inicio / Buscar / Biblioteca / Perfil + mini player encima | — |
| FT-SCR-004 | Home "Online" | Descubrir | FT-FUNC-003/004/017/026/031 | Campo "Buscar" inerte, disco giratorio con imagen remota fija, carrusel "Albums", lista "Para ti" (`principal_screen.dart:86-146`) | Tocar álbum, canción, "Ver todos", pull-to-refresh | Buscador que no busca; disco decorativo que ocupa el primer scroll; "Ver todos" de "Para ti" solo imprime; error = `Text("Error")` sin reintento ni scroll (`:133-137`); mezcla "Albums"/"Para ti" | `GestureDetector` sin feedback táctil; tamaños fijos; sin `tooltip` | Home por secciones con estado de carga tipo skeleton, saludo contextual, "Continuar escuchando" | FT-EP-001, FT-EP-002 |
| FT-SCR-005 | Todos los álbumes | Explorar | FT-FUNC-005 | `AppBarCarrousel("Albums")`, grid 2 columnas (`collections_carousel.dart:45,82-88`) | Tocar álbum | Sin ordenación ni filtros; error sin reintento | Portadas sin descripción | Grid con filtros por autor/fecha | FT-EP-002 |
| FT-SCR-006 | Detalle de álbum | Ver y reproducir | FT-FUNC-006 | Portada 180×180, título, botón "Play" fijo de ancho (`album_page.dart:77-122`) | Play (vacío), atrás | **Sin lista de pistas**, Play sin acción; `int.parse(widget.album.id)` frágil (`:133`) | Botón sin etiqueta semántica | Header con portada grande, metadatos, Play/Shuffle, lista de pistas con duración | FT-EP-001 (`idCollection`) |
| FT-SCR-007 | Reproductor | Reproducir | FT-FUNC-007–013 | Portada rotando, título/artista, slider, 3 controles activos + 5 stubs (`player_carousel.dart`, `player_page.dart:126-159`) | Play/pausa, prev/next (sin efecto) | Slider fijo, tiempos "--:--", botón play siempre en estado "play" (`player_page.dart:82,88,94`), prev/next inertes, 5 botones que no hacen nada | Controles sin `tooltip`; contraste no gestionado sobre la portada | Reproductor completo + mini player persistente + cola | FT-EP-001, FT-EP-003 |
| FT-SCR-008 | Descargas | — | FT-FUNC-015 | `Container()` (`download_page.dart:21-23`) | — | Tab vacío en la barra principal | — | Mover a Biblioteca cuando exista | — |
| FT-SCR-009 | Favoritas | — | FT-FUNC-014 | `Container()` (`favorite_page.dart:14-16`) | — | Tab vacío | — | Mover a Biblioteca | — |
| FT-SCR-010 | Ajustes "General" | Configurar | FT-FUNC-020/021 | Header, switch modo oscuro, `ExpansionTile` con 19 colores, enlace a Información (`settings_screen.dart:53-187`) | Cambiar tema/color, ir a Información | 19 colores de acento sin criterio de marca; `print(value)` en producción (`:107`) | Cuadros de color 40×40 sin etiqueta | Ajustes agrupados (Apariencia, Audio, Almacenamiento, Cuenta) | SharedPreferences |
| FT-SCR-011 | Información | Créditos/contacto | FT-FUNC-023/025/032 | `ListCell` con versión, tienda, autor, sponsor, correo, agradecimientos (`about.dart:53-180`) | Abrir enlaces, diálogos | Texto placeholder "Agradecimiento especial hacia" ×4 (`:175`); diálogo dice "mail" pero abre WhatsApp (`dialog_presentation.dart:81`); enlace Play Store con id incorrecto | — | Pantalla "Acerca de" breve con enlaces legales (privacidad, licencias) | package_info |
| FT-SCR-012 | Changelog | Novedades | FT-FUNC-024 | Markdown remoto (`changelog.dart:58-77`) | Tocar enlaces | Contenido de otra app; error sin reintento; fuente `ProductSans` inexistente (`:70`) | — | Eliminar del MVP | FT-EP-004 |
| FT-SCR-013 | MenuScreen | — | — | Código muerto | — | — | — | Eliminar | — |

**Diagnóstico UX global [Código]:** la app expone cuatro pestañas de las que solo una y media funcionan, un buscador que no busca, un reproductor con cinco botones inertes y un flujo de álbum roto. El usuario percibe una app incompleta. No hay mini player, así que al volver atrás desde el reproductor se pierde el contexto visual de lo que suena.

---

## 3.2 Nueva arquitectura de información

### 3.2.1 Principios

1. **El reproductor es persistente:** mini player anclado sobre la barra de pestañas en toda la app; se expande a pantalla completa con un gesto vertical (patrón Spotify/Apple Music).
2. **Cuatro pestañas, no cinco:** Inicio, Buscar, Biblioteca, Perfil. "Explorar" se integra en Buscar (estado vacío con categorías y géneros, patrón Spotify) para no duplicar superficies de descubrimiento en un catálogo pequeño.
3. **Biblioteca unificada:** favoritos, playlists, descargas e historial viven en una pestaña con filtros tipo chips, en vez de pestañas separadas vacías.
4. **Nada en la barra principal que no funcione.** Las funciones futuras no aparecen hasta existir.
5. **Acceso sin cuenta:** el catálogo se escucha sin registrarse; la cuenta se pide solo al guardar algo (favorito, playlist, descarga). Depende de FT-Q-009.

### 3.2.2 Mapa de navegación

```mermaid
flowchart TB
  SPL[Splash nativo] --> ONB{Primera vez?}
  ONB -->|sí| OB[Onboarding 2-3 pasos]
  ONB -->|no| TABS
  OB --> TABS
  subgraph TABS["Shell con pestañas + Mini player persistente"]
    direction LR
    HOME[Inicio]
    SEARCH[Buscar / Explorar]
    LIB[Biblioteca]
    PROF[Perfil]
  end
  HOME --> ALB[Detalle de álbum]
  HOME --> ART[Detalle de artista]
  HOME --> PL[Detalle de playlist editorial]
  HOME --> NEW[Nuevos lanzamientos]
  SEARCH --> RES[Resultados]
  SEARCH --> GEN[Género / categoría]
  RES --> ALB & ART & SONG[Detalle de canción]
  GEN --> RES
  ART --> DISC[Discografía] --> ALB
  LIB --> FAV[Favoritos]
  LIB --> MYPL[Mis playlists] --> PLD[Detalle playlist] --> EDPL[Crear / editar playlist]
  LIB --> DL[Descargas]
  LIB --> HIST[Historial]
  PROF --> SET[Ajustes]
  SET --> AQ[Calidad de audio]
  SET --> STO[Almacenamiento]
  SET --> ACC[Cuenta]
  SET --> ABOUT[Acerca de]
  PROF --> LOGIN[Iniciar sesión] --> REG[Registro]
  LOGIN --> FORGOT[Recuperar contraseña]
  MINI[Mini player] -->|swipe up / tap| FULL[Reproductor completo]
  FULL --> QUEUE[Cola]
  FULL --> LYR[Letras]
  FULL --> DEV[Dispositivos]
  FULL --> OPT[Opciones: temporizador, velocidad, compartir]
```

---

## 3.3 Propuesta de pantallas

Prioridad: **P0** MVP (fases 1–2 del roadmap), **P1** biblioteca (fase 3), **P2** avanzado (fase 4), **P3** diferenciación (fase 5). "Endpoints" referencia al BFF propuesto en el documento 02 §2.4.4; "Brecha" marca lo que el backend actual no ofrece.

### Plantilla de wireframe (ASCII)

Los wireframes son conceptuales; muestran jerarquía, no dimensiones.

### Acceso

#### FT-UX-001 Splash
- Objetivo: arranque instantáneo con marca. Prioridad **P0**. Justificación: reemplaza la espera artificial de 2 s (FT-SCR-001).
- Funcionalidades: splash nativo (Android 12+ SplashScreen API, iOS LaunchScreen), precarga de sesión y de la cola persistida.
- Jerarquía: logo centrado sobre fondo de marca. Sin botón.
- Navegación: → Onboarding (primera vez) o → Shell.
- Endpoints: ninguno. Estados: no aplica. Offline: idéntico.
- Accesibilidad: respeta "reducir movimiento".
- Criterio de aceptación: la primera pantalla interactiva aparece en < 1,5 s en gama media (ver documento 08).

#### FT-UX-002 Onboarding
- Objetivo: explicar la propuesta de valor en 2–3 pasos y pedir permisos necesarios (notificaciones solo si se usan). **P1**. Justificación: la app actual no explica nada; un catálogo de música cristiana a capela se beneficia de contexto ("escucha coros sin instrumentos, sin conexión").
- Acciones: Siguiente / Saltar / Empezar. Gestos: swipe horizontal.
- Estados: no requiere datos. Offline: funciona.
- Aceptación: se muestra una sola vez; "Saltar" visible en todos los pasos.

```
┌──────────────────────────┐
│  ● ○ ○            Saltar │
│                          │
│   [ ilustración ]        │
│                          │
│  Coros a capela, en      │
│  cualquier momento       │
│  Texto breve…            │
│                          │
│        [ Siguiente ]     │
└──────────────────────────┘
```

#### FT-UX-003 Inicio de sesión · FT-UX-004 Registro · FT-UX-005 Recuperación de contraseña
- Objetivo: identidad para guardar favoritos/playlists/descargas. **P1** (condicionado a FT-Q-009; si se decide "sin cuentas", se sustituyen por identidad local del dispositivo).
- Funcionalidades: email + contraseña, proveedores sociales (Apple obligatorio en iOS si hay login social), "continuar sin cuenta".
- Jerarquía: logo pequeño, formulario, CTA primario, enlace secundario.
- Endpoints: `POST /v1/auth/login`, `POST /v1/auth/register`, `POST /v1/auth/forgot`, `POST /v1/auth/refresh`. **Brecha: no existen.**
- Estados: validación inline (zod), error de credenciales, sin red (deshabilitar envío, mensaje).
- Accesibilidad: labels asociados, autofill, teclado adecuado, errores anunciados.
- Aceptación: el usuario puede completar el flujo solo con teclado/lector de pantalla; nunca se bloquea la escucha por no tener cuenta.

### Descubrimiento

#### FT-UX-010 Home
- Objetivo: reanudar y descubrir. **P0**. Justificación: la Home actual mezcla decoración (disco) con dos listas; se reorganiza por intención.
- Secciones (orden): saludo contextual ("Buenos días") · **Continuar escuchando** (última cola persistida) · **Nuevos lanzamientos** (`release_date`) · **Álbumes** (carrusel, existente FT-FUNC-003) · **Artistas** · **Para ti** (lista de canciones, existente FT-FUNC-004; sin recomendación real hasta tener señales) · **Por momento del día** (P3, ver §3.5).
- Jerarquía visual: título de sección L, carruseles de portadas 140–160 px, lista de canciones con portada 48 px.
- Componentes reutilizables: `SectionHeader`, `AlbumCard`, `ArtistCard`, `TrackRow`, `SkeletonRow`.
- Acciones: tocar ítem → detalle; long-press en canción → bottom sheet contextual (añadir a cola, favorito, playlist, ir al álbum/artista, compartir). Pull-to-refresh.
- Endpoints: `GET /v1/home` (agregado por el BFF) o `GET /v1/albums?sort=release_date`, `GET /v1/songs`, `GET /v1/artists`.
- Estados: carga = skeleton por sección; vacío = "Aún no hay música publicada" con ilustración; error = tarjeta con "Reintentar" por sección (no toda la pantalla).
- Offline: muestra "Continuar escuchando" y descargas; secciones remotas en caché con banner "Sin conexión".
- Accesibilidad: carruseles navegables con lector; cada portada con etiqueta "Álbum X de Y".
- Aceptación: primera pintura con datos en caché < 500 ms; ninguna sección bloquea a las demás.

```
┌──────────────────────────┐
│ Buenos días        (🔔)  │
│ Continuar escuchando     │
│ [▢ título · artista ▶]   │
│ Nuevos lanzamientos    › │
│ [▢][▢][▢][▢]             │
│ Álbumes                › │
│ [▢][▢][▢][▢]             │
│ Para ti                  │
│ ▢ Canción · Artista   ⋮  │
│ ▢ Canción · Artista   ⋮  │
├──────────────────────────┤
│ ▢ Sonando · Artista  ▶ ⏭ │  ← mini player
├──────────────────────────┤
│ Inicio  Buscar  Bibl.  Yo│
└──────────────────────────┘
```

#### FT-UX-011 Buscar / Explorar (estado inicial)
- Objetivo: punto único de búsqueda y exploración. **P0**. Justificación: el buscador actual es inerte (FT-FUNC-017); el backend ya filtra por título/autor/tag.
- Funcionalidades: campo de búsqueda con historial reciente; grid de **géneros/tags** y categorías (Adoración, Alabanza, Himnos, Infantil, por idioma…); accesos a "Nuevos lanzamientos" y "Artistas".
- Endpoints: `GET /v1/tags`, `GET /v1/search?q=&type=`. Brecha: `tags` existe solo embebido en canciones; necesita endpoint propio.
- Estados: sin resultados = sugerencias; error = reintentar; offline = búsqueda local sobre biblioteca descargada.
- Accesibilidad: campo con `accessibilityLabel`, botón limpiar.
- Aceptación: resultados en < 300 ms desde caché local para prefijos ya buscados; debounce 300 ms.

#### FT-UX-012 Resultados de búsqueda
- **P0**. Secciones: Mejor resultado · Canciones · Álbumes · Artistas · Playlists, con chips de filtro arriba. Long-press contextual. Estado "sin resultados para X" con sugerencia de términos. Aceptación: resaltar coincidencias; navegación a cada detalle.

#### FT-UX-013 Género / categoría
- **P1**. Lista paginada de canciones y álbumes de un tag; botón "Reproducir todo" y "Aleatorio". Endpoint `GET /v1/tags/{id}/songs?page=`.

#### FT-UX-014 Nuevos lanzamientos
- **P1**. Grid de álbumes ordenado por `release_date`, agrupado por mes. Endpoint `GET /v1/albums?sort=-release_date&page=`.

#### FT-UX-015 Recomendaciones ("Para ti" ampliado)
- **P2**. Requiere señales (historial, favoritos). Sin ellas, se muestra "Popular" (conteo de reproducciones en el BFF). Brecha total.

### Contenido musical

#### FT-UX-020 Detalle de artista
- **P0**. Justificación: el artista existe en datos (`fullname`, `id_Autor`) pero no como pantalla. Header con foto/portada, nombre, "Reproducir" y "Aleatorio"; secciones Canciones populares (5) · Álbumes · Acerca de (si hay bio). Endpoints `GET /v1/artists/{id}`, `GET /v1/artists/{id}/albums`. Brecha: entidad artista no expuesta.

#### FT-UX-021 Detalle de álbum
- **P0**. Repara FT-SCR-006. Header con portada grande (parallax), título, artista (enlace), año, nº de pistas, duración total; botones Reproducir / Aleatorio / ❤ / ⬇ (P2) / ⋮; lista de pistas numerada con duración e indicador de "sonando". Long-press contextual. Endpoint `GET /v1/albums/{id}` (incluye pistas). Estados: skeleton; error con reintento; offline si descargado. Aceptación: tocar una pista reemplaza la cola por el álbum empezando en esa pista.

```
┌──────────────────────────┐
│ ‹                     ⋮  │
│      ┌──────────┐        │
│      │  PORTADA │        │
│      └──────────┘        │
│  Título del álbum        │
│  Artista · 2020 · 12 ♪   │
│  [▶ Reproducir] [🔀]  ❤ ⬇│
│ 1 Canción uno      3:21 ⋮│
│ 2 Canción dos      4:02 ⋮│
│ 3 ▶ Sonando…       2:58 ⋮│
└──────────────────────────┘
```

#### FT-UX-022 Detalle de canción (bottom sheet)
- **P0** como bottom sheet contextual, no pantalla. Acciones: Reproducir ahora, Siguiente en cola, Añadir a la cola, ❤, Añadir a playlist, Descargar (P2), Ir al álbum, Ir al artista, Compartir (P2), Ver letra (P2).

#### FT-UX-023 Detalle de playlist (editorial y personal)
- **P1**. Igual que álbum, con portada compuesta (4 portadas) para listas personales, autor de la lista, botón Editar si es propia.

#### FT-UX-024 Discografía
- **P1**. Lista completa de álbumes del artista con orden por fecha/nombre.

### Reproducción

#### FT-UX-030 Mini player
- **P0**. Justificación: la app actual lo tiene comentado (FT-FUNC-027). Barra de 64 px sobre las pestañas: portada 40 px, título y artista en marquee, botón play/pausa, siguiente; barra de progreso de 2 px en el borde superior. Swipe horizontal cambia de pista; swipe up o tap expande. Se oculta solo cuando no hay cola. Accesibilidad: anuncia cambios de pista. Aceptación: visible en todas las rutas del shell; nunca tapa contenido (padding inferior gestionado).

#### FT-UX-031 Reproductor completo
- **P0**. Repara FT-SCR-007. Portada grande con fondo degradado derivado de la portada; título/artista; slider con tiempos reales y scrubbing; controles: shuffle, anterior, play/pausa (64 px), siguiente, repeat (off/all/one); fila secundaria: ❤, letra (P2), cola, dispositivos (P2), ⋮ (temporizador, velocidad, compartir). Gestos: swipe down cierra; swipe horizontal en portada cambia pista. Estados: buffering (spinner en play), error ("No se pudo reproducir. Reintentar / Saltar"). Offline: funciona con descargas; si la pista no está descargada, muestra aviso. Accesibilidad: slider ajustable con pasos de 5 s; etiquetas de estado. Aceptación: cambio de pista < 300 ms con precarga; posición restaurada tras reinicio de la app.

```
┌──────────────────────────┐
│ ⌄        Álbum X       ⋮ │
│      ┌────────────┐      │
│      │            │      │
│      │  PORTADA   │      │
│      │            │      │
│      └────────────┘      │
│  Título de la canción  ❤ │
│  Artista                 │
│  ●───────────────── 1:12 │
│  0:00               3:45 │
│   🔀   ⏮   (▶)   ⏭   🔁  │
│   ♪letra   ☰cola   ⊡dev  │
└──────────────────────────┘
```

#### FT-UX-032 Cola de reproducción
- **P0** (ver/saltar), reordenar **P1**. Lista "Sonando" + "Siguiente en la cola" + "Siguiente de: Álbum X"; drag handle para reordenar; swipe para quitar; botón "Limpiar". Persistida localmente.

#### FT-UX-033 Letras
- **P2**. Texto plano con scroll; sincronizadas **P3** si el backend aporta LRC. Brecha total.

#### FT-UX-034 Selección de dispositivos
- **P2**. Hoja con salida actual (altavoz, auriculares, Bluetooth) y AirPlay/Chromecast cuando estén soportados (05 §5.2).

#### FT-UX-035 Opciones de reproducción
- **P1**: temporizador de apagado (15/30/45/60 min, fin de pista), velocidad (P3 — poco útil en música), calidad de streaming (ligada a FT-UX-052).

#### FT-UX-036 Temporizador de apagado
- **P1**. Incluido en FT-UX-035; justificado por uso nocturno/devocional (ver §3.5).

### Biblioteca

#### FT-UX-040 Biblioteca (raíz)
- **P1**. Chips: Todo · Favoritos · Playlists · Álbumes · Artistas · Descargas · Historial. Lista con orden "Recientes / A–Z". Estado vacío por chip con CTA ("Explora y marca ❤ lo que te guste"). Offline: muestra solo descargas por defecto.

#### FT-UX-041 Favoritos
- **P1**. Lista de canciones con Reproducir/Aleatorio; sincronizada con cuenta o local. Endpoints `GET/PUT/DELETE /v1/me/favorites`. Brecha total.

#### FT-UX-042 Mis playlists · FT-UX-043 Crear/editar playlist
- **P1**. Crear (nombre, portada opcional), añadir desde bottom sheet, reordenar, eliminar, privacidad (P3). Endpoints `/v1/me/playlists`. Brecha total.

#### FT-UX-044 Descargas
- **P2** (depende de FT-Q-007 derechos). Lista de álbumes/canciones descargadas, espacio usado, "Descargar solo con Wi-Fi", eliminar. Estado: progreso por ítem.

#### FT-UX-045 Historial
- **P1**. Últimas 100 reproducciones, agrupadas por día, local primero; sincronización P2.

#### FT-UX-046 Música local
- **P3 / probablemente Won't**: el valor de FaithTunes es su catálogo curado; la música local la cubren otras apps (FT-Q-012).

### Usuario

#### FT-UX-050 Perfil
- **P1**. Avatar/nombre o "Invitado", estadísticas ligeras (minutos escuchados), accesos a Ajustes y Cuenta.

#### FT-UX-051 Ajustes
- **P0** (mínimo: apariencia, acerca de). Grupos: Apariencia (claro/oscuro/sistema; se elimina el selector de 19 acentos a favor de la paleta de marca), Reproducción (calidad, crossfade P3, normalización P3), Almacenamiento, Notificaciones, Cuenta, Acerca de (versión, licencias OSS, privacidad, contacto). Reemplaza FT-SCR-010/011/012.

#### FT-UX-052 Calidad de audio · FT-UX-053 Gestión de almacenamiento · FT-UX-054 Preferencias · FT-UX-055 Gestión de cuenta
- **P2**. Calidad: streaming Wi-Fi / datos / descargas (depende de que el backend ofrezca variantes; brecha). Almacenamiento: caché de audio e imágenes, descargas, "Liberar". Cuenta: cambiar correo/contraseña, cerrar sesión, eliminar cuenta (obligatorio en App Store si hay registro).

### Resumen de pantallas propuestas

| Prioridad | Pantallas |
|---|---|
| P0 (MVP) | FT-UX-001, 010, 011, 012, 020, 021, 022, 030, 031, 032, 051 |
| P1 | FT-UX-002, 003–005, 013, 014, 023, 024, 035, 036, 040–043, 045, 050 |
| P2 | FT-UX-015, 033, 034, 044, 052–055 |
| P3 | FT-UX-046 y los elementos de §3.5 |

Pantallas propuestas cuyo backend no existe hoy (brecha explícita): auth (003–005), artistas (020, 024), tags (011, 013), favoritos/playlists/historial (041–045), letras (033), calidad (052), recomendaciones (015). El documento 02 §2.4.3 las lista como endpoints nuevos.

---

## 3.4 Design System "FaithTunes"

### 3.4.1 Identidad visual
- **Concepto:** "voz y luz". La música a capela es voz humana sin instrumentos; la identidad usa formas suaves, mucho espacio negativo y un color cálido de acento sobre bases profundas. Evita el morado/verde de Spotify y el rojo de Apple Music.
- **Logo:** monograma "FT" en forma de onda de voz; versión monocroma para notificaciones.
- **Tono de copy:** cercano, sereno, en español neutro; sin anglicismos salvo términos técnicos.

### 3.4.2 Paleta

| Token | Light | Dark | Uso |
|---|---|---|---|
| `color.primary` | `#1F3A5F` (azul profundo) | `#8FB3E8` | Marca, CTA secundarios |
| `color.accent` | `#E9A23B` (ámbar cálido) | `#F2B85A` | Play, progreso, foco |
| `color.bg` | `#FFFFFF` | `#0E1420` | Fondo |
| `color.surface` | `#F5F7FA` | `#161E2C` | Cards, sheets |
| `color.surface2` | `#E9EDF3` | `#1F2A3A` | Hover/pressed, chips |
| `color.text` | `#101828` | `#F2F5F9` | Texto principal |
| `color.textMuted` | `#5B6B80` | `#9AA8BB` | Secundario |
| `color.border` | `#D7DEE8` | `#2A3648` | Divisores |
| `color.success` | `#2E9E6B` | `#5BC594` | Descarga completa |
| `color.warning` | `#D98B1F` | `#F0B35C` | Sin conexión |
| `color.error` | `#C73E3E` | `#F07171` | Error de reproducción |
| `color.overlay` | `rgba(16,24,40,.6)` | `rgba(0,0,0,.6)` | Sobre portadas |

Contraste: texto sobre `bg` ≥ 7:1; `accent` sobre `bg` dark ≥ 4.5:1 para texto grande; los iconos sobre portada siempre con `overlay`. Nota: la paleta actual (`theme.dart`: `#6990AF`, `#73AFB0`, `#121A26`) se reutiliza parcialmente en espíritu (azules fríos) pero se reemplaza (ver 06 FT-REUSE-021).

### 3.4.3 Tipografía
- Familia: **Inter** (UI) o la del sistema (SF Pro / Roboto) para rendimiento; opcional **Fraunces** para títulos editoriales de playlists devocionales. Lato (actual) se descarta por limitación de pesos incluidos (solo Regular está en el bundle).
- Escala (sp/pt, line-height): `display` 32/40 · `h1` 24/32 · `h2` 20/28 · `title` 16/24 semibold · `body` 15/22 · `caption` 13/18 · `micro` 11/16. Respeta el escalado dinámico del sistema (prohibido fijar `textScaleFactor`, cf. FT-DEBT-015), con tope 1.5× en el reproductor.

### 3.4.4 Espaciado, radios, iconografía
- Espaciado base 4: `xs 4 · s 8 · m 12 · l 16 · xl 24 · xxl 32`. Márgenes de pantalla 16; separación entre secciones 24.
- Radios: portadas 8, cards 12, bottom sheets 20 superior, botones píldora 999, mini player 16 superior.
- Iconos: Phosphor o Lucide (trazo 1.5–2), 24 px por defecto, 32 px en controles del reproductor, botón play 64 px.

### 3.4.5 Componentes

| Componente | Variantes | Estados | Notas |
|---|---|---|---|
| `Button` | primary (accent), secondary (outline), ghost, icon | default, pressed, disabled, loading | Altura 48; área táctil mínima 44 |
| `AlbumCard` / `ArtistCard` | 120/140/160 px; artista circular | loading skeleton, offline badge | Portada con `fadeIn` |
| `TrackRow` | numerada, con portada, en cola (drag) | sonando (ecualizador animado), descargada, no disponible | Long-press → `TrackSheet` |
| `Cover` | 40/48/64/160/full | placeholder con iniciales | Cache de imágenes; variantes por tamaño |
| `Skeleton` | row, card, header | — | Shimmer suave 1.2 s; respeta reducir movimiento |
| `BottomSheet` | contextual, selector, formulario | — | Drag handle; cierra con swipe |
| `Modal` | confirmación, info | — | Solo para acciones destructivas |
| `Chip` | filtro, género, estado | selected | Scroll horizontal |
| `MiniPlayer`, `FullPlayer`, `QueueList`, `Seekbar` | — | buffering, error | Ver §3.3 |
| `EmptyState` | por contexto | — | Ilustración + título + CTA |
| `Toast/Snackbar` | info, éxito, error, sin conexión | — | Posición sobre el mini player |

### 3.4.6 Animaciones y microinteracciones
- Transición mini → full player: shared element de la portada (250–300 ms, curva `easeOutCubic`).
- Botón play: morph play↔pausa 150 ms; pulso sutil en buffering.
- Ecualizador animado en la pista que suena (3 barras).
- Portada en reproducción: rotación opcional solo si "reducir movimiento" está desactivado (homenaje al disco actual, FT-FUNC-031).
- Skeletons en lugar de spinners para listas.

### 3.4.7 Dark mode, light mode, accesibilidad, tablets
- Dark por defecto (coherente con apps de música y con el tema oscuro por defecto del código actual, `theme_change_bloc.dart:43`), opción claro y "sistema".
- Accesibilidad: contraste AA mínimo, AAA en texto principal; todos los controles con etiqueta; orden de foco lógico; soporte a VoiceOver/TalkBack en el reproductor (anunciar "Reproduciendo X de Y"); reducir movimiento; tamaño de texto dinámico; objetivos táctiles ≥ 44 px.
- Tablets: layout de dos columnas en Home y detalle (lista + panel), reproductor como panel lateral persistente en landscape; breakpoints 600 y 840 dp.

---

## 3.5 Oportunidades de diferenciación

**Evidencia de identidad [Código/Inferido]:** nombre de paquete `church_of_christ`, descripción "application for Acapella music", agradecimientos a "Iglesia de Cristo GT", y nombre comercial propuesto "FaithTunes". Hay una oportunidad clara de especializarse en **música cristiana a capela / adoración**, donde las plataformas generalistas no curan ni contextualizan.

Separación: **existente** = lo que la app hace hoy (documento 01); **idea de producto** = lo siguiente. Ninguna de estas ideas forma parte del MVP salvo decisión explícita en 07/09.

| Idea | Descripción | Por qué encaja | Dependencias | Sugerencia de fase |
|---|---|---|---|---|
| Playlists por momento del día | "Amanecer", "Culto", "Noche de reflexión", curadas por editor | Uso devocional diario; el catálogo es pequeño y curable a mano | Playlists editoriales en el BFF | Fase 3 (editorial) |
| Música para oración / reflexión / adoración | Categorías de intención, no solo géneros | Diferencia frente a tags genéricos | `tags` + curación | Fase 3 |
| Selecciones por estado de ánimo | Chips "Gratitud", "Consuelo", "Alegría" | Patrón YouTube Music adaptado al contexto espiritual | Etiquetado editorial | Fase 5 |
| Contenido devocional ligado a música | Texto breve (versículo/reflexión) asociado a una playlist o canción; no es una app de Biblia | Profundiza el vínculo con el usuario | Nuevo modelo `Devotional` | Fase 5 |
| Letras sincronizadas | Especialmente valiosas en a capela para cantar en congregación | Alta utilidad en culto | LRC en backend | Fase 4 (texto) / 5 (sync) |
| Descubrimiento de artistas independientes | Perfiles de coros y grupos locales, "Nuevo del mes" | El catálogo nace de la comunidad | Entidad artista + envío de material | Fase 5 |
| Playlists colaborativas | Listas compartidas por una congregación o grupo | Uso comunitario | Auth + permisos | Fase 5 |
| Temporizador de apagado | Dormir con música | Patrón estándar, alto valor en este nicho | Ninguna | Fase 3 |
| Modo "culto" / pantalla de letra grande | Letra a pantalla completa con alto contraste para proyectar o seguir en grupo | Escenario real de uso | Letras | Fase 5 |

Riesgo a vigilar: no convertir la app en un portal religioso general; la propuesta se mantiene centrada en **escuchar música**. La monetización (donaciones, suscripción) queda en 09 FT-Q-008.
