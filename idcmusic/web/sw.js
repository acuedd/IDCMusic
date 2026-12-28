// Service worker de Acaplayer. Sustituye al de Flutter, que ya no guarda nada.
importScripts('offline_core.js', 'offline_audio.js');

// Lo rellena tools/web/build.sh: al cambiar, el navegador ve una versión nueva.
const BUILD = '__BUILD_ID__';
const MAX_IMAGES = 400;
const scope = self.registration.scope;
const net = (request, init) => fetch(request, init);

async function installShell() {
  const response = await fetch('precache-manifest.json', { cache: 'reload' });
  if (!response.ok) throw new Error(`precache-manifest.json: http ${response.status}`);
  const manifest = await response.json();
  // A medio publicar, sw.js y el manifiesto pueden ser de compilaciones distintas.
  if (manifest.build !== BUILD) throw new Error('El manifiesto es de otra compilación');
  await AcaOffline.install({ caches, fetch: net, manifest, scope });
}

// Sin `skipWaiting`: la versión nueva espera a que se toque «Actualizar».
self.addEventListener('install', (event) => event.waitUntil(installShell()));

self.addEventListener('activate', (event) => event.waitUntil(
  AcaOffline.activate({ caches, build: BUILD }).then(() => self.clients.claim()),
));

self.addEventListener('message', (event) => {
  if (event.data?.type === 'SKIP_WAITING') self.skipWaiting();
});

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET') return;
  switch (AcaOffline.routeOf(request.url, scope)) {
    case 'shell':
      event.respondWith(AcaOffline.handleShell(request, { caches, fetch: net, build: BUILD, scope }));
      break;
    case 'image':
      event.respondWith(AcaOffline.handleImage(request, { caches, fetch: net, max: MAX_IMAGES }));
      break;
    case 'audio':
      event.respondWith(AcaOffline.handleAudio(request, { caches, fetch: net }));
      break;
  }
});
