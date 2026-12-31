// Lógica del service worker, sin tocar globales: cada función recibe `caches`
// y `fetch`, así se prueba con Node (tools/web/test). `sw.js` la carga con
// `importScripts`.
(() => {
  const SHELL_PREFIX = 'acaplayer-shell-';
  const IMAGE_CACHE = 'acaplayer-img-v1';

  /** Qué hacer con una petición: 'shell', 'image', 'audio', 'api' u 'other'. */
  function routeOf(url, scope) {
    const target = new URL(url);
    const base = new URL(scope);
    if (target.origin !== base.origin) return 'other';
    const path = target.pathname;
    if (path.includes('webservice.php')) return 'api';
    // `media.php` es el proxy de los audios de Drive.
    if (/\.(mp3|m4a|aac|ogg|wav)$/i.test(path) || path.endsWith('/media.php')) return 'audio';
    if (path.startsWith(base.pathname)) return 'shell';
    if (/\.(png|jpe?g|webp|gif)$/i.test(path)) return 'image';
    return 'other';
  }

  /** Cascarón de la compilación activa; lo que no esté guardado va a la red. */
  async function handleShell(request, { caches, fetch, build, scope = request.url }) {
    const name = SHELL_PREFIX + build;
    // `open` crearía la caché: solo se abre si la instalación la dejó.
    if (await caches.has(name)) {
      const cache = await caches.open(name);
      const key = request.mode === 'navigate' ? new URL('index.html', scope).href : request.url;
      const saved = await cache.match(key, { ignoreSearch: true });
      if (saved) return saved;
    }
    return fetch(request);
  }

  /** Portadas: red primero, y la copia guardada si no hay red. */
  async function handleImage(request, { caches, fetch, max }) {
    let response;
    try {
      response = await fetch(request);
    } catch (error) {
      const saved = await (await caches.open(IMAGE_CACHE)).match(request);
      if (saved) return saved;
      throw error;
    }
    if (response.status === 200) {
      const copy = response.clone();
      try {
        const cache = await caches.open(IMAGE_CACHE);
        await cache.put(request, copy);
        await trimCache(cache, max);
      } catch (_) {
        // Sin espacio para la copia: la portada se ve igual.
      }
    }
    return response;
  }

  /** Deja como mucho [max] entradas; `keys()` va de la más antigua a la más nueva. */
  async function trimCache(cache, max) {
    const keys = await cache.keys();
    for (const key of keys.slice(0, Math.max(0, keys.length - max))) await cache.delete(key);
  }

  /** `assets/a%20b.png` en disco se pide como `a%2520b.png`. */
  const fileUrl = (file, scope) =>
    new URL(encodeURI(file).replace(/[?#]/g, encodeURIComponent), scope).href;

  /** Si la caché [name] ya tiene todas las [urls]; no la crea. */
  async function isComplete(caches, name, urls) {
    if (!(await caches.has(name))) return false;
    const cache = await caches.open(name);
    for (const url of urls) if (!(await cache.match(url))) return false;
    return true;
  }

  // Hay alojamientos que añaden su propio script a cada página HTML: la de
  // entrada se guarda tal como llega. El código que carga sí se comprueba.
  const AS_SERVED = new Set(['index.html']);

  async function sha256(blob) {
    const digest = await crypto.subtle.digest('SHA-256', await blob.arrayBuffer());
    return Array.from(new Uint8Array(digest), (byte) => byte.toString(16).padStart(2, '0')).join('');
  }

  /**
   * Descarga el cascarón entero, comprueba cada archivo contra el manifiesto y
   * solo entonces lo guarda: o todo o nada.
   */
  async function install({ caches, fetch, manifest, scope }) {
    const files = await Promise.all(manifest.files.map(async (file) => {
      const url = fileUrl(file, scope);
      const response = await fetch(url, { cache: 'reload' });
      if (response.status !== 200) throw new Error(`${file}: http ${response.status}`);
      const body = await response.blob();
      // Mientras se publica, el servidor mezcla archivos de dos compilaciones.
      if (!AS_SERVED.has(file) && await sha256(body) !== manifest.hashes?.[file]) {
        throw new Error(`${file}: no es de esta compilación`);
      }
      // Se rehace la respuesta: una redirigida no sirve para navegar.
      const type = response.headers.get('Content-Type');
      return [url, new Response(body, { headers: type ? { 'Content-Type': type } : {} })];
    }));
    const name = SHELL_PREFIX + manifest.build;
    // Reinstalación de una compilación ya guardada: puede ser la que se está
    // sirviendo, así que ni se reescribe ni se arriesga a borrarla.
    if (await isComplete(caches, name, files.map(([url]) => url))) return;
    try {
      const cache = await caches.open(name);
      for (const [url, response] of files) await cache.put(url, response);
    } catch (error) {
      await caches.delete(name);
      throw error;
    }
  }

  /**
   * Borra los cascarones anteriores al de [build]; audio y portadas se quedan.
   * `keys()` va en orden de creación: uno posterior es de una versión que se
   * está instalando, y lo borrará la que se active después.
   */
  async function activate({ caches, build }) {
    const shells = (await caches.keys()).filter((name) => name.startsWith(SHELL_PREFIX));
    const older = shells.slice(0, Math.max(0, shells.indexOf(SHELL_PREFIX + build)));
    for (const name of older) await caches.delete(name);
  }

  self.AcaOffline = { routeOf, handleShell, handleImage, trimCache, install, activate };
})();
