# 04 — Propuesta de nueva arquitectura

> Arquitectura para la reconstrucción de FaithTunes en **React Native + Expo + TypeScript** (decisión en el documento 05), con un **BFF en NestJS**. El reproductor se trata como componente central. Se evita la complejidad innecesaria: Clean Architecture ligera, módulos por funcionalidad, sin DDD táctico completo (el dominio es pequeño: canción, álbum, artista, tag, playlist, usuario).

---

## 4.0 Decisiones de estilo arquitectónico

| Patrón | ¿Se adopta? | Cómo | Por qué |
|---|---|---|---|
| Clean Architecture | **Sí, en 3 capas** (presentation / domain+application / infrastructure) | Dominio en TS puro sin React ni RN; infraestructura implementa puertos | Testabilidad del motor de audio y de la cola sin emulador |
| Modular por funcionalidades | **Sí** | `src/features/<feature>/{ui,application,domain,infrastructure}` + `src/core` + `src/shared` | Límites claros, ESLint `no-restricted-imports` entre features |
| DDD | **Solo estratégico** (lenguaje ubicuo, agregados `Queue` y `Playlist`); sin eventos de dominio ni repositorios genéricos | — | El coste del DDD táctico no se justifica |
| Repository Pattern | **Sí**, para catálogo (remoto+caché), biblioteca (SQLite) y sesión | Interfaces en dominio | Permite cambiar backend legado → BFF v1 |
| Use Cases | **Sí, finos**: funciones puras/async (`playAlbum`, `toggleFavorite`) | Carpeta `application/` | Evita lógica en componentes (FT-DEBT-010) |
| Dependency Injection | **Ligera**: contenedor manual tipado (`createContainer()`) + React Context para el árbol | Sin frameworks de DI | Suficiente y explícito |
| MVVM | **Hooks como ViewModel** (`usePlayerViewModel`) sobre stores Zustand | — | Idiomático en React |
| Orientado a eventos | **Solo en el reproductor**: el motor nativo emite eventos → `PlaybackStore` → UI | — | Única fuente de verdad: el motor |

---

## 4.1 Arquitectura general

### 4.1.1 Capas y responsabilidades

| Capa | Responsabilidad | Puede depender de | Nunca depende de |
|---|---|---|---|
| **Presentation** | Pantallas (Expo Router), componentes, hooks de vista, navegación, i18n | Application, Shared UI | Infrastructure directa |
| **Application** | Casos de uso, orquestación, stores (Zustand), queries (React Query) | Domain, puertos | React Native APIs |
| **Domain** | Entidades, value objects, reglas (p. ej. `Queue.next()` con repeat/shuffle), puertos (interfaces) | Nada externo | Todo lo demás |
| **Infrastructure** | Adaptadores: API client generado (orval), SQLite, MMKV, SecureStore, `AudioEngine` (RNTP), descargas, analytics | Domain (implementa puertos), SDKs nativos | Presentation |
| **Data** | Esquemas SQLite (Drizzle), migraciones, mapeadores DTO↔entidad | Domain | Presentation |
| **Shared** | Design system (tokens, componentes), utilidades, tipos comunes, logger | — | Features |
| **Native Services** | Módulos nativos y config plugins (audio service, splash, deep links) | — | — |

### 4.1.2 Diagrama de componentes

```mermaid
flowchart TB
  subgraph P["Presentation (Expo Router)"]
    Tabs["Shell: Inicio · Buscar · Biblioteca · Perfil"]
    Mini[MiniPlayer]
    Full[FullPlayer / Queue]
    Screens[Pantallas de feature]
  end
  subgraph A["Application"]
    UC[Casos de uso]
    PS[(PlaybackStore - Zustand)]
    RQ[(React Query cache)]
    LS[(LibraryStore)]
  end
  subgraph D["Domain"]
    Ent[Entidades: Song, Album, Artist, Tag, Playlist, User]
    Q[Agregado Queue: next/prev/shuffle/repeat]
    Ports[Puertos: AudioEngine, CatalogRepo, LibraryRepo, SessionRepo, DownloadManager]
  end
  subgraph I["Infrastructure"]
    API[Cliente API generado - orval/ky]
    DB[(SQLite + Drizzle)]
    KV[(MMKV)]
    SEC[(SecureStore)]
    AE[AudioEngine RNTP adapter]
    DL[Downloads - expo-file-system]
    OBS[Sentry / Analytics]
  end
  subgraph N["Native Services"]
    TP[TrackPlayer service - foreground + media session]
    OS[Lock screen · Bluetooth · Audio focus]
  end
  subgraph B["Backend"]
    BFF[BFF NestJS v1 - OpenAPI]
    LEG["Legado webservice.php (adaptador opcional)"]
    CDN[(Object storage + CDN audio/imágenes)]
  end
  P --> A --> D
  A --> Ports
  Ports -.implementa.- I
  AE --> TP --> OS
  API --> BFF
  BFF --> LEG
  BFF --> CDN
  AE -->|stream| CDN
  DL --> CDN
```

### 4.1.3 Reglas de dependencia (ESLint)

- `features/*/domain` no importa de `react`, `react-native`, `expo-*` ni de otras features.
- Una feature solo importa de otra a través de su `index.ts` público.
- `shared/ui` no importa de `features`.
- `infrastructure` no importa de `presentation`.

---

## 4.2 Propuesta de módulos

| ID | Módulo | Responsabilidad | Dependencias permitidas | Interfaces públicas (ejemplos) | Datos administrados | Casos de uso | Estrategia de pruebas |
|---|---|---|---|---|---|---|---|
| FT-MOD-001 | `core/api-client` | Cliente generado desde OpenAPI (orval), interceptores, errores tipados | — | `api.songs.list()`, `ApiError` | — | — | Contract tests contra el OpenAPI; MSW |
| FT-MOD-002 | `features/auth` | Sesión, tokens, refresh, "continuar sin cuenta" | api-client, secure-store | `useSession()`, `signIn`, `signOut`, `SessionRepo` | tokens, usuario actual | login, register, forgot, refresh, logout | Unit (refresh race), integration con MSW |
| FT-MOD-003 | `features/user` | Perfil, preferencias sincronizadas | auth, api-client | `useProfile()` | perfil | updateProfile, deleteAccount | Unit |
| FT-MOD-004 | `features/catalog` | Canciones, álbumes, artistas, tags, nuevos lanzamientos | api-client, data | `useAlbum(id)`, `useArtist(id)`, `CatalogRepo` | caché de metadatos | getHome, getAlbum, getArtist, listNewReleases | Unit mappers; integration queries |
| FT-MOD-005 | `features/search` | Búsqueda remota + local, historial de búsquedas | catalog, library | `useSearch(q)` | historial de búsquedas | search, recentSearches | Unit debounce; E2E |
| FT-MOD-006 | `features/library` | Favoritos, playlists personales, historial de reproducción | data, auth (opcional), api-client | `useFavorites()`, `usePlaylists()`, `LibraryRepo` | tablas locales + sync | toggleFavorite, createPlaylist, addToPlaylist, recordPlay | Unit sobre SQLite en memoria |
| FT-MOD-007 | `features/player` | Reproductor: dominio `Queue`, `PlaybackStore`, UI mini/full/cola, `AudioEngine` port + adaptador RNTP | catalog (lee), library (historial), downloads (resuelve URI) | `usePlayback()`, `player.playAlbum(id, startAt)`, `AudioEngine` | cola, posición, modo repeat/shuffle | play, pause, seek, next, prev, enqueue, setRepeat, toggleShuffle, restoreSession | Unit del agregado `Queue` (100 %); integration con `FakeAudioEngine`; E2E en dispositivo |
| FT-MOD-008 | `features/downloads` | Descargas, almacenamiento, política Wi-Fi | data, catalog | `useDownloads()`, `DownloadManager` | archivos + índice SQLite | download, cancel, remove, resolveLocalUri | Integration con FS temporal |
| FT-MOD-009 | `features/settings` | Apariencia, calidad, almacenamiento, acerca de | mmkv | `useSettings()` | preferencias | setTheme, setQuality, clearCache | Unit |
| FT-MOD-010 | `features/notifications` (P2) | Push (nuevos lanzamientos) | expo-notifications | `registerDevice` | token push | — | Integration |
| FT-MOD-011 | `core/analytics` | Eventos de producto y métricas de audio (opt-in) | Sentry/PostHog | `track(event)` | — | — | Unit (no envía en test) |
| FT-MOD-012 | `shared/ui` | Design system: tokens, componentes, iconos, skeletons | unistyles, reanimated | `Button`, `TrackRow`, `Cover`, `BottomSheet` | — | — | Component tests + Storybook RN |
| FT-MOD-013 | `core/data` | SQLite (Drizzle), migraciones, MMKV, persistencia de React Query | expo-sqlite, mmkv | `db`, `kv` | esquemas | — | Migration tests |
| FT-MOD-014 | `core/connectivity` | Estado de red, cola de operaciones pendientes | NetInfo | `useNetwork()` | — | — | Unit |

Nota: "Artists", "Albums" y "Music Catalog" se consolidan en `catalog`; "Favorites" y "Playlists" en `library`; "Playback Queue" dentro de `player`; "Offline" se reparte entre `downloads`, `data` y `connectivity`. Menos módulos, límites más nítidos.

---

## 4.3 Arquitectura del reproductor

### 4.3.1 Principios

1. **Un único motor activo**: el servicio nativo de RNTP es la única instancia; el `AudioEngine` adapter es un singleton inyectado.
2. **Fuente de verdad = motor**: la UI nunca "adivina" el estado (cf. bug `isPlaying=false` fijo, documento 01 FT-FUNC-008). El motor emite eventos → `PlaybackStore` → UI.
3. **El dominio decide, el motor ejecuta**: `Queue` (TS puro) calcula el siguiente índice según repeat/shuffle; el adaptador solo recibe "reproduce índice N".
4. **Persistencia continua**: cola, índice, posición (cada 5 s y en pausa) y modo en SQLite/MMKV → recuperación tras cierre.
5. **Resolución de fuente en un punto**: `SourceResolver` devuelve `file://` si hay descarga, si no URL remota (firmada si aplica).

### 4.3.2 Alcance MVP vs. posterior

| Capacidad | MVP | Posterior |
|---|---|---|
| Streaming HTTP progresivo (MP3/AAC) | ✔ | — |
| Cola, next/prev, seek, repeat (off/all/one), shuffle | ✔ | — |
| Background, lock screen, Bluetooth/AVRCP, audio focus, interrupciones (llamada, unplug) | ✔ | — |
| Persistencia de cola y recuperación de sesión | ✔ | — |
| Manejo de errores con reintento y salto | ✔ | — |
| Precarga de la siguiente pista (buffer) | ✔ (nativo de RNTP) | — |
| Reproducción offline | — | Fase 4 |
| URLs firmadas con renovación | Solo si el backend lo exige | Fase 2–4 |
| Streaming adaptativo (HLS) | — | Solo si aparece catálogo con bitrates; probablemente nunca para a capela |
| Gapless real, crossfade | — | Fase 5, evaluación de módulo nativo propio |
| Temporizador de apagado | — | Fase 3 |
| Android Auto / CarPlay / Cast | — | Fase 5 |
| Gestión de batería/datos (calidad por red, limitar precarga en datos) | Básico (precarga 1 pista) | Fase 4 (ajustes de calidad) |

### 4.3.3 Diagrama de estados del reproductor

```mermaid
stateDiagram-v2
  [*] --> Idle
  Idle --> Loading: load(queue, index)
  Loading --> Buffering: source resolved
  Buffering --> Playing: ready y autoplay
  Buffering --> Paused: ready sin autoplay
  Playing --> Paused: pause() / interruption begin
  Paused --> Playing: play() / interruption end (if was playing)
  Playing --> Buffering: underrun
  Playing --> Loading: next()/prev()/skipTo()
  Paused --> Loading: next()/prev()/skipTo()
  Playing --> Ended: fin de pista, cola agotada, repeat off
  Loading --> Error: source/network failure
  Buffering --> Error: playback failure
  Error --> Loading: retry (max 2) o skip
  Error --> Paused: give up
  Ended --> Idle: clearQueue()
  Ended --> Loading: play()
  Paused --> Idle: stop()
  Playing --> Idle: stop()
  note right of Paused
    Posición y cola persistidas
    cada 5 s y en cada transición
  end note
```

### 4.3.4 Diagrama de secuencia: reproducir un álbum

```mermaid
sequenceDiagram
  actor U as Usuario
  participant UI as AlbumScreen
  participant UC as playAlbum (use case)
  participant CR as CatalogRepo
  participant Q as Queue (domain)
  participant SR as SourceResolver
  participant AE as AudioEngine (RNTP)
  participant N as Servicio nativo / Media session
  participant PS as PlaybackStore
  participant DB as SQLite

  U->>UI: toca pista 3
  UI->>UC: playAlbum(albumId, startIndex=2)
  UC->>CR: getAlbum(albumId) [caché React Query]
  CR-->>UC: Album{tracks}
  UC->>Q: Queue.from(tracks, startIndex, mode)
  UC->>SR: resolve(track) for each (lazy)
  SR-->>UC: uri (file:// o https://)
  UC->>AE: setQueue(tracks, startIndex) ; play()
  AE->>N: reset + add + skip + play
  N-->>AE: event PlaybackState(buffering)
  AE-->>PS: state=buffering
  PS-->>UI: spinner en botón play
  N-->>AE: PlaybackState(playing), ActiveTrackChanged
  AE-->>PS: state=playing, currentIndex
  PS->>DB: persist(queue, index, position)
  PS-->>UI: MiniPlayer visible, fila "sonando"
  N-->>AE: PlaybackProgress (cada 1 s)
  AE-->>PS: position
  U->>N: pulsa "siguiente" en lock screen
  N-->>AE: RemoteNext
  AE->>Q: next()
  Q-->>AE: index
  AE->>N: skip(index)
```

### 4.3.5 Puerto `AudioEngine` (contrato)

```ts
// src/features/player/domain/ports/AudioEngine.ts
export interface AudioEngine {
  setQueue(tracks: PlayableTrack[], startIndex: number): Promise<void>;
  play(): Promise<void>;
  pause(): Promise<void>;
  stop(): Promise<void>;
  seekTo(seconds: number): Promise<void>;
  skipTo(index: number): Promise<void>;
  setRepeatMode(mode: 'off' | 'queue' | 'track'): Promise<void>;
  updateTrackSource(index: number, uri: string): Promise<void>; // URL renovada
  getPosition(): Promise<number>;
  on(event: EngineEvent, handler: (payload: EnginePayload) => void): () => void;
}
```

El shuffle vive en `Queue` (orden virtual) para que el motor no necesite reordenar; `repeat: track` se delega al motor.

---

## 4.4 Gestión de datos

| Preocupación | Estrategia |
|---|---|
| Estado local de UI | `useState`/hooks por componente |
| Estado global de cliente | Zustand: `PlaybackStore`, `SettingsStore`, `SessionStore` (persistidos en MMKV con `persist`) |
| Server state | React Query con `staleTime` por recurso: Home 5 min, álbum 1 h, artista 1 h, búsqueda 30 s; `persistQueryClient` en MMKV para arranque offline |
| Persistencia estructurada | SQLite (expo-sqlite + Drizzle): tablas `songs_cache`, `albums_cache`, `artists_cache`, `favorites`, `playlists`, `playlist_items`, `history`, `queue_state`, `downloads` |
| Caché de metadatos | Capa de catálogo escribe en SQLite lo que llega del BFF (write-through); lecturas offline desde SQLite |
| Caché de imágenes | `expo-image` con caché en disco; variantes por tamaño desde el CDN (`?w=`) |
| Caché de audio | Solo descargas explícitas (Fase 4). Sin caché transparente de streams en MVP (RNTP no la ofrece; evaluar módulo propio en Fase 5) |
| Sincronización | Biblioteca local primero; con sesión, cola de operaciones `outbox` (favoritos/playlists) enviada al reconectar; `updatedAt` en servidor |
| Conflictos | Last-write-wins por ítem con `updatedAt`; para playlists, merge por operaciones (add/remove/move) para no perder cambios |
| Paginación | Cursor-based en el BFF (`?cursor=&limit=`), `useInfiniteQuery` |
| Invalidación | Por clave (`['album', id]`), tras mutaciones de biblioteca; push silencioso (P2) para nuevos lanzamientos |
| Offline-first | Sí para biblioteca, cola y descargas; "online-first con caché" para catálogo |

---

## 4.5 Comunicación con APIs

| Elemento | Decisión |
|---|---|
| Cliente HTTP | `ky` con `prefixUrl`, `timeout: 15 s`, `retry: {limit: 2, methods: ['get']}` con backoff |
| Generación | `orval` desde `openapi.json` del BFF (NestJS `@nestjs/swagger`) → hooks `useListSongs`, tipos `SongDto`, mocks MSW para tests |
| Interceptores | `beforeRequest`: `Authorization: Bearer`, `Accept-Language`, `X-App-Version`; `afterResponse`: 401 → refresh único (mutex) y reintento; mapeo a `ApiError{code, message, retryable}` |
| Autenticación | JWT corto (15 min) + refresh (30 días) en SecureStore; "modo invitado" sin tokens |
| Errores | Tipos discriminados: `NetworkError`, `TimeoutError`, `HttpError(status)`, `ValidationError`; la UI muestra mensajes por tipo y botón Reintentar (cf. FT-DEBT-009) |
| Cancelación | `AbortSignal` de React Query en cada request |
| Conectividad | `NetInfo` → React Query `onlineManager`; banner global "Sin conexión"; mutaciones en `outbox` |
| Validación de contratos | `zod` en los límites críticos (login, playlists) + contract tests en CI contra el OpenAPI publicado por el BFF |
| Adaptador del legado | Solo en el BFF (NestJS): módulo `LegacyCatalogAdapter` que llama a `webservice.php` (si se restablece) y mapea `resources`/`detailCollections` a `SongDto`/`AlbumDto`. La app móvil nunca habla con el PHP |

---

## 4.6 Seguridad y privacidad

| Tema | Recomendación |
|---|---|
| Credenciales | Tokens en `expo-secure-store` (Keychain/Keystore); nunca en MMKV ni AsyncStorage |
| Sesiones | Refresh rotativo; revocación en servidor al cerrar sesión; cierre de sesión en todos los dispositivos |
| Datos personales | Mínimos: email y nombre opcional; sin teléfono. Eliminación de cuenta desde la app (requisito App Store). Política de privacidad pública |
| Contenido descargado | Archivos en directorio privado de la app (`documentDirectory`), nombres opacos (hash), sin exposición a MediaStore; cifrado solo si los derechos lo exigen (FT-Q-007) |
| Secretos | Ninguno en el bundle; claves de terceros vía `EXPO_PUBLIC_*` solo si son públicas por diseño (p. ej. DSN de Sentry); el resto en el BFF |
| URLs de reproducción | Preferir URLs firmadas con expiración (p. ej. 1 h) emitidas por el BFF; el motor renueva vía `updateTrackSource` al recibir 403 |
| Permisos | Solo los necesarios: notificaciones (opt-in), red. Sin almacenamiento externo, sin contactos |
| Logs | `logger` con niveles; en producción solo `warn/error` a Sentry, sin PII, sin URLs firmadas completas. Elimina el patrón de `print` en producción (FT-DEBT-017) |
| Transporte | HTTPS obligatorio; `usesCleartextTraffic=false`; ATS por defecto; certificado válido en el backend (cf. FT-DEBT-003) |
| Privacidad en analítica | Opt-in, identificadores anónimos, sin contenido de búsqueda en claro |
| Datos personales del autor | Eliminar teléfonos, correos y nombres hardcodeados (FT-DEBT-020); usar formulario de contacto o página web |

---

## 4.7 Estructura del proyecto

```
faithtunes/                         # monorepo (pnpm workspaces + Turborepo)
├── apps/
│   ├── mobile/                     # Expo app
│   │   ├── app/                    # Expo Router (rutas)
│   │   │   ├── (tabs)/
│   │   │   │   ├── _layout.tsx     # shell + MiniPlayer
│   │   │   │   ├── index.tsx       # Inicio
│   │   │   │   ├── search.tsx
│   │   │   │   ├── library.tsx
│   │   │   │   └── profile.tsx
│   │   │   ├── album/[id].tsx
│   │   │   ├── artist/[id].tsx
│   │   │   ├── playlist/[id].tsx
│   │   │   ├── player.tsx          # modal full player
│   │   │   ├── (auth)/sign-in.tsx
│   │   │   └── _layout.tsx         # providers, splash, restore session
│   │   ├── src/
│   │   │   ├── core/{api-client,data,connectivity,analytics,di}/
│   │   │   ├── features/
│   │   │   │   ├── player/{domain,application,infrastructure,ui}/
│   │   │   │   ├── catalog/…
│   │   │   │   ├── search/…
│   │   │   │   ├── library/…
│   │   │   │   ├── downloads/…
│   │   │   │   ├── auth/…
│   │   │   │   └── settings/…
│   │   │   └── shared/{ui,theme,i18n,utils}/
│   │   ├── plugins/                # config plugins (audio service, splash)
│   │   ├── e2e/                    # Maestro flows
│   │   ├── app.config.ts
│   │   └── eas.json
│   └── bff/                        # NestJS
│       └── src/{catalog,library,auth,media,legacy-adapter}/
├── packages/
│   ├── api-contract/               # openapi.json + cliente generado (orval)
│   ├── domain/                     # (opcional) entidades compartidas app/BFF
│   └── config/                     # eslint, tsconfig, prettier
└── docs/                           # esta documentación
```

### Ejemplos representativos

**Entidad y agregado (domain)** — `apps/mobile/src/features/player/domain/Queue.ts`

```ts
export type Song = { id: string; title: string; artistName: string; albumId: string; durationSec: number; coverUrl: string };
export type RepeatMode = 'off' | 'queue' | 'track';

export class Queue {
  private constructor(
    readonly items: readonly Song[],
    readonly order: readonly number[],   // orden virtual (shuffle)
    readonly cursor: number,             // posición en `order`
    readonly repeat: RepeatMode,
    readonly shuffle: boolean,
  ) {}

  static from(items: Song[], startIndex: number, repeat: RepeatMode = 'off'): Queue {
    const order = items.map((_, i) => i);
    return new Queue(items, order, order.indexOf(startIndex), repeat, false);
  }

  get current(): Song | undefined { return this.items[this.order[this.cursor]]; }

  next(): Queue | null {
    if (this.repeat === 'track') return this;
    if (this.cursor + 1 < this.order.length) return this.with({ cursor: this.cursor + 1 });
    return this.repeat === 'queue' ? this.with({ cursor: 0 }) : null;
  }

  toggleShuffle(rng: () => number = Math.random): Queue {
    const currentIdx = this.order[this.cursor];
    if (this.shuffle) {
      const order = this.items.map((_, i) => i);
      return this.with({ order, cursor: order.indexOf(currentIdx), shuffle: false });
    }
    const rest = this.order.filter(i => i !== currentIdx).sort(() => rng() - 0.5);
    return this.with({ order: [currentIdx, ...rest], cursor: 0, shuffle: true });
  }

  private with(p: Partial<Pick<Queue, 'order' | 'cursor' | 'repeat' | 'shuffle'>>): Queue {
    return new Queue(this.items, p.order ?? this.order, p.cursor ?? this.cursor, p.repeat ?? this.repeat, p.shuffle ?? this.shuffle);
  }
}
```

**Caso de uso (application)** — `features/player/application/playAlbum.ts`

```ts
export const makePlayAlbum = (deps: { catalog: CatalogRepo; engine: AudioEngine; resolver: SourceResolver; store: PlaybackStore }) =>
  async (albumId: string, startIndex = 0) => {
    const album = await deps.catalog.getAlbum(albumId);
    const queue = Queue.from(album.tracks, startIndex, deps.store.getState().repeat);
    const playable = await Promise.all(album.tracks.map(t => deps.resolver.resolve(t)));
    deps.store.getState().setQueue(queue);
    await deps.engine.setQueue(playable, startIndex);
    await deps.engine.play();
  };
```

**Repositorio (infrastructure)** — `features/catalog/infrastructure/HttpCatalogRepo.ts`

```ts
export class HttpCatalogRepo implements CatalogRepo {
  constructor(private api: ApiClient, private db: Db) {}
  async getAlbum(id: string): Promise<Album> {
    const dto = await this.api.albums.getAlbum(id);          // generado por orval
    const album = toAlbum(dto);                              // DTO → entidad
    await this.db.albumsCache.upsert(album);                 // write-through
    return album;
  }
}
```

**Servicio / adaptador de audio (infrastructure)** — `features/player/infrastructure/TrackPlayerEngine.ts`

```ts
import TrackPlayer, { Event, RepeatMode as TPRepeat, State } from 'react-native-track-player';

export class TrackPlayerEngine implements AudioEngine {
  async setQueue(tracks: PlayableTrack[], startIndex: number) {
    await TrackPlayer.reset();
    await TrackPlayer.add(tracks.map(t => ({ id: t.id, url: t.uri, title: t.title, artist: t.artistName, artwork: t.coverUrl, duration: t.durationSec })));
    await TrackPlayer.skip(startIndex);
  }
  play = () => TrackPlayer.play();
  pause = () => TrackPlayer.pause();
  stop = () => TrackPlayer.stop();
  seekTo = (s: number) => TrackPlayer.seekTo(s);
  skipTo = (i: number) => TrackPlayer.skip(i);
  setRepeatMode = (m: RepeatModeDomain) => TrackPlayer.setRepeatMode(m === 'track' ? TPRepeat.Track : TPRepeat.Off);
  async updateTrackSource(i: number, uri: string) { await TrackPlayer.updateMetadataForTrack(i, { url: uri } as never); }
  getPosition = async () => (await TrackPlayer.getProgress()).position;
  on(event: EngineEvent, handler: (p: EnginePayload) => void) {
    const map = { stateChanged: Event.PlaybackState, trackChanged: Event.PlaybackActiveTrackChanged, progress: Event.PlaybackProgressUpdated, error: Event.PlaybackError } as const;
    const sub = TrackPlayer.addEventListener(map[event], handler as never);
    return () => sub.remove();
  }
}
```

**Componente visual (presentation)** — `features/player/ui/MiniPlayer.tsx`

```tsx
export function MiniPlayer() {
  const { current, state, position, duration, toggle, next } = usePlayback();
  const router = useRouter();
  if (!current) return null;
  return (
    <Pressable accessibilityRole="button" accessibilityLabel={`Reproductor. ${current.title}, ${current.artistName}`} onPress={() => router.push('/player')} style={styles.bar}>
      <ProgressHairline value={duration ? position / duration : 0} />
      <Cover uri={current.coverUrl} size={40} />
      <View style={styles.meta}><Marquee text={current.title} /><Text style={styles.sub}>{current.artistName}</Text></View>
      <IconButton icon={state === 'playing' ? 'pause' : 'play'} loading={state === 'buffering'} onPress={toggle} accessibilityLabel={state === 'playing' ? 'Pausar' : 'Reproducir'} />
      <IconButton icon="skip-forward" onPress={next} accessibilityLabel="Siguiente" />
    </Pressable>
  );
}
```

**Prueba automatizada** — `features/player/domain/Queue.test.ts`

```ts
describe('Queue', () => {
  const songs = [s('a'), s('b'), s('c')];
  it('avanza y termina con repeat off', () => {
    const q = Queue.from(songs, 1);
    expect(q.next()?.current?.id).toBe('c');
    expect(q.next()!.next()).toBeNull();
  });
  it('vuelve al inicio con repeat queue', () => {
    expect(Queue.from(songs, 2, 'queue').next()?.current?.id).toBe('a');
  });
  it('shuffle mantiene la pista actual al frente y es reversible', () => {
    const q = Queue.from(songs, 1).toggleShuffle(() => 0.3);
    expect(q.current?.id).toBe('b');
    expect(q.toggleShuffle().order).toEqual([0, 1, 2]);
  });
});
```

**Prueba de integración del motor** — con `FakeAudioEngine` (implementa `AudioEngine`, emite eventos manualmente) se verifica que `PlaybackStore` persiste la cola al cambiar de pista y restaura sesión al arrancar, sin dispositivo.
