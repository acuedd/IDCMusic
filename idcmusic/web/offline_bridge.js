// Puente entre la app (lib/service/offline_bridge_web.dart) y el navegador:
// descargas, espacio, instalación y versión nueva. La fábrica recibe el
// navegador por parámetro para probarla con Node (tools/web/test).
(() => {
  const AUDIO_CACHE = 'acaplayer-audio-v1';

  function createBridge({ caches, fetch, navigator, window }) {
    const workers = navigator.serviceWorker;
    let installEvent = null;
    let updateRequested = false;

    // Se escucha desde ya: el navegador lo lanza una vez, antes de que la app
    // haya arrancado.
    window.addEventListener('beforeinstallprompt', (event) => {
      event.preventDefault();
      installEvent = event;
    });
    window.addEventListener('appinstalled', () => { installEvent = null; });

    function supported() {
      return Boolean(window.isSecureContext && 'caches' in window && workers?.controller);
    }

    /** Descarga [url] entera y solo entonces la guarda; avisa del avance 0..1. */
    async function download(url, onProgress) {
      const response = await fetch(url);
      if (response.status !== 200) throw new Error(`http ${response.status}`);
      // Comprimido, el tamaño declarado no es el que se recibe.
      const total = response.headers.has('Content-Encoding') ? 0 : Number(response.headers.get('Content-Length'));
      const chunks = [];
      let received = 0;
      let notified = 0;
      const reader = response.body.getReader();
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        chunks.push(value);
        received += value.byteLength;
        const progress = total > 0 ? received / total : 0;
        if (progress - notified >= 0.02 || (progress >= 1 && notified < 1)) {
          notified = progress;
          onProgress(progress);
        }
      }
      if (total > 0 && received !== total) throw new Error('descarga incompleta');
      const body = new Blob(chunks);
      const cache = await caches.open(AUDIO_CACHE);
      await cache.put(url, new Response(body, {
        headers: {
          'Content-Type': response.headers.get('Content-Type') ?? 'audio/mpeg',
          'Content-Length': `${body.size}`,
        },
      }));
      if (notified < 1) onProgress(1);
    }

    async function remove(url) {
      await (await caches.open(AUDIO_CACHE)).delete(url);
    }

    async function entries() {
      const cache = await caches.open(AUDIO_CACHE);
      return Promise.all((await cache.keys()).map(async (request) => {
        const response = await cache.match(request);
        return { url: request.url, bytes: Number(response?.headers.get('Content-Length') ?? 0) };
      }));
    }

    async function estimate() {
      const { usage = 0, quota = 0 } = (await navigator.storage?.estimate?.()) ?? {};
      return { usage, quota, persisted: (await navigator.storage?.persisted?.()) ?? false };
    }

    async function requestPersistence() {
      return (await navigator.storage?.persist?.()) ?? false;
    }

    function installState() {
      if (navigator.standalone || window.matchMedia('(display-mode: standalone)').matches) return 'standalone';
      if (installEvent) return 'canInstall';
      const agent = navigator.userAgent;
      // El iPad se anuncia como Mac: lo delata la pantalla táctil.
      const ios = /iPhone|iPad|iPod/.test(agent) || (/Macintosh/.test(agent) && navigator.maxTouchPoints > 1);
      // Chrome, Firefox y Edge de iOS también dicen «Safari».
      return ios && /Safari/.test(agent) && !/CriOS|FxiOS|EdgiOS|OPiOS/.test(agent) ? 'iosSafari' : 'none';
    }

    async function promptInstall() {
      const event = installEvent;
      installEvent = null; // Cada evento sirve para un solo diálogo.
      await event?.prompt();
    }

    /** Llama a [callback] cuando haya una versión instalada y en espera. */
    async function onUpdateReady(callback) {
      if (!workers) return;
      const registration = await workers.ready;
      // Sin nadie al mando es la primera visita, no una versión nueva.
      const notify = () => { if (registration.waiting && workers.controller) callback(); };
      const watch = (worker) => worker?.addEventListener('statechange', () => {
        if (worker.state === 'installed') notify();
      });
      notify();
      watch(registration.installing);
      registration.addEventListener('updatefound', () => watch(registration.installing));
    }

    async function applyUpdate() {
      if (updateRequested) return;
      updateRequested = true;
      const { waiting } = await workers.ready;
      // Otra pestaña pudo activarla ya: basta con recargar.
      if (!waiting) return window.location.reload();
      workers.addEventListener('controllerchange', () => window.location.reload(), { once: true });
      waiting.postMessage({ type: 'SKIP_WAITING' });
    }

    return {
      supported, download, remove, entries, estimate, requestPersistence,
      installState, promptInstall, onUpdateReady, applyUpdate,
    };
  }

  globalThis.AcaBridgeFactory = { createBridge };
  if (typeof window !== 'undefined') {
    window.acaplayerOffline = createBridge({
      // En contexto no seguro `caches` no existe.
      caches: window.caches, fetch: window.fetch.bind(window), navigator: window.navigator, window,
    });
  }
})();
