import assert from 'node:assert/strict';
import { test } from 'node:test';

import { FakeCaches, fakeFetch, loadWebScript } from './fakes.mjs';

loadWebScript('offline_bridge.js');
const { createBridge } = globalThis.AcaBridgeFactory;

const url = 'https://acaplayer.info/audio/1.mp3';
const trozo = (n) => new Uint8Array(n).fill(7);

/** Cuerpo de 1000 bytes en cuatro trozos; con [corte] se rompe a la mitad. */
function cuerpo({ corte = false } = {}) {
  let i = 0;
  return new ReadableStream({
    pull(controller) {
      if (corte && i === 2) return controller.error(new TypeError('network error'));
      if (i++ === 4) return controller.close();
      controller.enqueue(trozo(250));
    },
  });
}

const respuesta = (body, headers = { 'Content-Length': '1000' }) =>
  () => new Response(body, { headers: { 'Content-Type': 'audio/mpeg', ...headers } });

/** Navegador mínimo: solo lo que el puente mira. */
function navegador({ respond, registration, media = false, navigator = {}, secure = true, controller = {} } = {}) {
  const caches = new FakeCaches();
  const window = Object.assign(new EventTarget(), {
    isSecureContext: secure,
    caches,
    matchMedia: () => ({ matches: media }),
    location: { recargas: 0, reload() { this.recargas++; } },
  });
  const serviceWorker = Object.assign(new EventTarget(), {
    controller,
    ready: registration ? Promise.resolve(registration) : new Promise(() => {}),
  });
  const nav = { userAgent: '', maxTouchPoints: 0, serviceWorker, ...navigator };
  const bridge = createBridge({ caches, fetch: fakeFetch(respond ?? (() => new Response(''))), navigator: nav, window });
  return { bridge, caches, window, serviceWorker };
}

const guardadas = async (caches) => (await caches.open('acaplayer-audio-v1')).urls;
const vuelta = () => new Promise((resolve) => setTimeout(resolve));

test('una descarga completa queda guardada entera y el avance llega a 1', async () => {
  const { bridge, caches } = navegador({ respond: respuesta(cuerpo()) });
  const avance = [];
  await bridge.download(url, (p) => avance.push(p));
  assert.deepEqual(avance, [0.25, 0.5, 0.75, 1]);
  const guardada = await (await caches.open('acaplayer-audio-v1')).match(url);
  assert.equal((await guardada.blob()).size, 1000);
  assert.equal(guardada.headers.get('Content-Type'), 'audio/mpeg');
  assert.deepEqual(await bridge.entries(), [{ url, bytes: 1000 }]);
});

test('un 404 rechaza y no guarda nada', async () => {
  const { bridge, caches } = navegador({ respond: () => new Response('no', { status: 404 }) });
  await assert.rejects(bridge.download(url, () => {}), /http 404/);
  assert.deepEqual(await guardadas(caches), []);
});

test('un cuerpo que se corta rechaza y no guarda nada', async () => {
  for (const respond of [respuesta(cuerpo({ corte: true })), respuesta(trozo(400))]) {
    const { bridge, caches } = navegador({ respond });
    await assert.rejects(bridge.download(url, () => {}));
    assert.deepEqual(await guardadas(caches), []);
  }
});

test('con el cuerpo comprimido el tamaño declarado no cuenta como corte', async () => {
  const respond = respuesta(trozo(1000), { 'Content-Length': '400', 'Content-Encoding': 'gzip' });
  const { bridge } = navegador({ respond });
  const avance = [];
  await bridge.download(url, (p) => avance.push(p));
  assert.deepEqual(await bridge.entries(), [{ url, bytes: 1000 }]);
  assert.equal(avance.at(-1), 1);
});

test('la falta de espacio llega con su nombre', async () => {
  const { bridge, caches } = navegador({ respond: respuesta(cuerpo()) });
  (await caches.open('acaplayer-audio-v1')).put = async () => {
    throw new DOMException('lleno', 'QuotaExceededError');
  };
  await assert.rejects(bridge.download(url, () => {}), { name: 'QuotaExceededError' });
});

test('remove quita solo esa descarga', async () => {
  const { bridge } = navegador({ respond: () => new Response(trozo(10)) });
  await bridge.download(url, () => {});
  await bridge.download(`${url}?b`, () => {});
  await bridge.remove(url);
  assert.deepEqual(await bridge.entries(), [{ url: `${url}?b`, bytes: 10 }]);
});

test('hay soporte solo con contexto seguro, Cache Storage y service worker activo', () => {
  assert.equal(navegador().bridge.supported(), true);
  assert.equal(navegador({ secure: false }).bridge.supported(), false);
  assert.equal(navegador({ controller: null }).bridge.supported(), false);
  assert.equal(navegador({ navigator: { serviceWorker: undefined } }).bridge.supported(), false);
});

test('estimate y requestPersistence funcionan con y sin navigator.storage', async () => {
  const storage = {
    estimate: async () => ({ usage: 5, quota: 10 }),
    persisted: async () => true,
    persist: async () => true,
  };
  const con = navegador({ navigator: { storage } }).bridge;
  assert.deepEqual(await con.estimate(), { usage: 5, quota: 10, persisted: true });
  assert.equal(await con.requestPersistence(), true);
  const sin = navegador().bridge;
  assert.deepEqual(await sin.estimate(), { usage: 0, quota: 0, persisted: false });
  assert.equal(await sin.requestPersistence(), false);
});

const iphone = 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 Version/18.0 Mobile/15E148 Safari/604.1';

test('installState distingue instalada, instalable y Safari de iPhone o iPad', async () => {
  const estado = (opciones) => navegador(opciones).bridge.installState();
  assert.equal(estado(), 'none');
  assert.equal(estado({ media: true }), 'standalone');
  assert.equal(estado({ navigator: { userAgent: iphone, standalone: true } }), 'standalone');
  assert.equal(estado({ navigator: { userAgent: iphone } }), 'iosSafari');
  assert.equal(estado({ navigator: { userAgent: iphone.replace('Version/18.0', 'CriOS/130.0') } }), 'none');
  // El iPad se anuncia como Mac; lo delata la pantalla táctil.
  const ipad = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 Version/18.0 Safari/605.1.15';
  assert.equal(estado({ navigator: { userAgent: ipad, maxTouchPoints: 5 } }), 'iosSafari');
  assert.equal(estado({ navigator: { userAgent: ipad } }), 'none');
});

test('promptInstall abre una vez el diálogo que guardó el navegador', async () => {
  const { bridge, window } = navegador();
  const evento = new Event('beforeinstallprompt', { cancelable: true });
  let abierto = 0;
  evento.prompt = async () => { abierto++; };
  window.dispatchEvent(evento);
  assert.ok(evento.defaultPrevented);
  assert.equal(bridge.installState(), 'canInstall');
  await bridge.promptInstall();
  await bridge.promptInstall();
  assert.equal(abierto, 1);
  assert.equal(bridge.installState(), 'none');
});

const registro = (waiting = null) => Object.assign(new EventTarget(), { waiting, installing: null });
const worker = () => Object.assign(new EventTarget(), {
  state: 'installing',
  mensajes: [],
  postMessage(m) { this.mensajes.push(m); },
});

test('avisa de una versión en espera, y applyUpdate la activa y recarga una vez', async () => {
  const waiting = worker();
  const { bridge, window, serviceWorker } = navegador({ registration: registro(waiting) });
  let avisos = 0;
  bridge.onUpdateReady(() => avisos++);
  await vuelta();
  assert.equal(avisos, 1);
  await bridge.applyUpdate();
  assert.deepEqual(waiting.mensajes, [{ type: 'SKIP_WAITING' }]);
  assert.equal(window.location.recargas, 0);
  serviceWorker.dispatchEvent(new Event('controllerchange'));
  serviceWorker.dispatchEvent(new Event('controllerchange'));
  assert.equal(window.location.recargas, 1);
});

test('avisa cuando la versión nueva termina de instalarse, pero no en la primera visita', async () => {
  for (const [controller, esperados] of [[{}, 1], [null, 0]]) {
    const registration = registro();
    const { bridge } = navegador({ registration, controller });
    let avisos = 0;
    bridge.onUpdateReady(() => avisos++);
    await vuelta();
    registration.installing = worker();
    registration.dispatchEvent(new Event('updatefound'));
    const nuevo = registration.installing;
    assert.equal(avisos, 0);
    nuevo.state = 'installed';
    registration.waiting = nuevo;
    nuevo.dispatchEvent(new Event('statechange'));
    assert.equal(avisos, esperados);
  }
});
