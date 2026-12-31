import assert from 'node:assert/strict';
import { test } from 'node:test';

import { FakeCache, FakeCaches, fakeFetch, loadWebScript, sha256, sinRed } from './fakes.mjs';

loadWebScript('offline_core.js');
const { routeOf, handleShell, handleImage, install, activate, trimCache } = globalThis.AcaOffline;

const scope = 'https://acaplayer.info/app/';
const portada = 'https://acaplayer.info/portadas/1.png';
const navegacion = { url: scope, mode: 'navigate' };

async function conCascaron(files) {
  const caches = new FakeCaches();
  const cache = await caches.open('acaplayer-shell-A');
  for (const [path, body] of Object.entries(files)) await cache.put(scope + path, new Response(body));
  return caches;
}

test('routeOf separa cascarón, API, audio y portadas', () => {
  const casos = {
    'https://acaplayer.info/app/index.html': 'shell',
    'https://acaplayer.info/app/main.dart.js': 'shell',
    'https://acaplayer.info/app/icons/Icon-192.png': 'shell',
    'https://acaplayer.info/webservice.php?op=1': 'api',
    'https://acaplayer.info/audio/Canto%201.mp3': 'audio',
    'https://acaplayer.info/audio/Canto.MP3': 'audio',
    // El proxy de los audios de Drive: lo descargado debe salir de la caché.
    'https://acaplayer.info/app/media.php?id=abc': 'audio',
    [portada]: 'image',
    'https://acaplayer.info/privacidad.html': 'other',
    'https://otro.example/a.png': 'other',
  };
  for (const [url, ruta] of Object.entries(casos)) assert.equal(routeOf(url, scope), ruta, url);
});

test('una navegación sin red se responde con el index.html guardado', async () => {
  const caches = await conCascaron({ 'index.html': 'inicio' });
  const fetch = sinRed();
  const response = await handleShell(navegacion, { caches, fetch, build: 'A', scope });
  assert.equal(await response.text(), 'inicio');
  assert.equal(fetch.calls.length, 0);
});

test('los archivos del cascarón se encuentran aunque lleven parámetros', async () => {
  const caches = await conCascaron({ 'main.dart.js': 'main' });
  const response = await handleShell({ url: `${scope}main.dart.js?v=2` }, { caches, fetch: sinRed(), build: 'A', scope });
  assert.equal(await response.text(), 'main');
});

test('sin caché activa, el cascarón va una vez a la red y no crea la caché', async () => {
  const caches = new FakeCaches();
  const fetch = fakeFetch(() => new Response('de la red'));
  const response = await handleShell(navegacion, { caches, fetch, build: 'A', scope });
  assert.equal(await response.text(), 'de la red');
  assert.equal(fetch.calls.length, 1);
  assert.equal(fetch.calls[0].request, navegacion);
  assert.deepEqual(await caches.keys(), []);
});

const files = ['index.html', 'main.dart.js', 'assets/con%20espacio.png'];
const hashes = Object.fromEntries(files.map((file) => [file, sha256('ok')]));
const manifest = { build: 'B', files, hashes };

test('la instalación guarda todos los archivos, con la ruta que pide el navegador', async () => {
  const caches = new FakeCaches();
  const fetch = fakeFetch(() => new Response('ok'));
  await install({ caches, fetch, manifest, scope });
  assert.deepEqual((await caches.open('acaplayer-shell-B')).urls, [
    `${scope}index.html`, `${scope}main.dart.js`, `${scope}assets/con%2520espacio.png`,
  ]);
  assert.ok(fetch.calls.every(({ init }) => init.cache === 'reload'));
});

test('si falla un archivo, por red o por estado, la instalación rechaza sin dejar caché', async () => {
  const fallos = [() => { throw new TypeError('sin red'); }, () => new Response('', { status: 404 })];
  for (const fallo of fallos) {
    const caches = await conCascaron({ 'index.html': 'anterior' });
    const fetch = fakeFetch((url) => (url.includes('espacio') ? fallo() : new Response('ok')));
    await assert.rejects(install({ caches, fetch, manifest, scope }));
    assert.deepEqual(await caches.keys(), ['acaplayer-shell-A']);
  }
});

test('una página a la que el alojamiento añade algo se guarda tal como llega', async () => {
  const caches = new FakeCaches();
  const fetch = fakeFetch((url) => new Response(url.endsWith('index.html') ? 'ok<script>del alojamiento</script>' : 'ok'));
  await install({ caches, fetch, manifest, scope });
  const guardada = await (await caches.open('acaplayer-shell-B')).match(`${scope}index.html`);
  assert.equal(await guardada.text(), 'ok<script>del alojamiento</script>');
});

test('el código alterado sí impide la instalación', async () => {
  const caches = new FakeCaches();
  const fetch = fakeFetch((url) => new Response(url.endsWith('main.dart.js') ? 'ok y algo más' : 'ok'));
  await assert.rejects(install({ caches, fetch, manifest, scope }), /main\.dart\.js/);
  assert.deepEqual(await caches.keys(), []);
});

test('un archivo sin huella en el manifiesto impide la instalación', async () => {
  const caches = new FakeCaches();
  const fetch = fakeFetch(() => new Response('ok'));
  await assert.rejects(install({ caches, fetch, manifest: { build: 'B', files }, scope }), /no es de esta compilación/);
  assert.deepEqual(await caches.keys(), []);
});

test('si no cabe el cascarón nuevo, la instalación rechaza y borra lo escrito', async () => {
  const caches = new FakeCaches();
  const cache = await caches.open('acaplayer-shell-B');
  let puestos = 0;
  cache.put = async () => { if (++puestos === 2) throw new Error('sin espacio'); };
  await assert.rejects(install({ caches, fetch: fakeFetch(() => new Response('ok')), manifest, scope }));
  assert.deepEqual(await caches.keys(), []);
});

test('la activación borra solo los cascarones anteriores', async () => {
  const caches = new FakeCaches();
  const nombres = [
    'acaplayer-shell-A', 'acaplayer-shell-B', 'acaplayer-audio-v1', 'acaplayer-img-v1', 'acaplayer-shell-C',
  ];
  for (const nombre of nombres) await caches.open(nombre);
  await activate({ caches, build: 'B' });
  assert.deepEqual(await caches.keys(), nombres.slice(1));
});

test('si el cascarón que se activa no está, la activación no borra ninguno', async () => {
  const caches = new FakeCaches();
  await caches.open('acaplayer-shell-A');
  await activate({ caches, build: 'B' });
  assert.deepEqual(await caches.keys(), ['acaplayer-shell-A']);
});

test('una portada ya vista se responde sin red; una nunca vista propaga el error', async () => {
  const caches = new FakeCaches();
  const fetch = fakeFetch(() => new Response('portada'));
  assert.equal(await (await handleImage({ url: portada }, { caches, fetch, max: 400 })).text(), 'portada');
  const guardada = await handleImage({ url: portada }, { caches, fetch: sinRed(), max: 400 });
  assert.equal(await guardada.text(), 'portada');
  await assert.rejects(handleImage({ url: `${portada}x` }, { caches, fetch: sinRed(), max: 400 }), TypeError);
});

test('una portada que falla en el servidor no se guarda', async () => {
  const caches = new FakeCaches();
  await handleImage({ url: portada }, { caches, fetch: fakeFetch(() => new Response('', { status: 404 })), max: 400 });
  await assert.rejects(handleImage({ url: portada }, { caches, fetch: sinRed(), max: 400 }));
});

test('recortar las portadas conserva 400 y quita las dos más antiguas', async () => {
  const cache = new FakeCache();
  const urls = Array.from({ length: 402 }, (_, i) => `https://acaplayer.info/p/${i}.png`);
  for (const url of urls) await cache.put(url, new Response('x'));
  await trimCache(cache, 400);
  assert.deepEqual(cache.urls, urls.slice(2));
});
