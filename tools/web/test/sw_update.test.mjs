// Actualizaciones con el `sw.js` real: qué queda guardado cuando la publicación
// o la instalación se cruzan con el cascarón que ya se está sirviendo.
import assert from 'node:assert/strict';
import { test } from 'node:test';

import { FakeCaches, loadWebScript, publish, savedInShell, startWorker } from './fakes.mjs';

loadWebScript('offline_core.js');

const sinEspacio = async () => { throw new DOMException('llena', 'QuotaExceededError'); };

async function conVersionActiva(server) {
  const caches = new FakeCaches();
  const worker = startWorker({ build: 'A', caches, server });
  await worker.dispatch('install');
  await worker.dispatch('activate');
  return caches;
}

test('a medio publicar no cambia el cascarón activo', async () => {
  const server = publish('A', 'vA');
  const caches = await conVersionActiva(server);
  // Ya se subió la app nueva; faltan sw.js y el manifiesto.
  server['main.dart.js'] = 'main vB';
  await assert.rejects(startWorker({ build: 'A', caches, server }).dispatch('install'), /main\.dart\.js/);
  assert.equal(await savedInShell(caches, 'A', 'main.dart.js'), 'main vA');
});

test('reinstalar la compilación activa no escribe en su caché ni la borra', async () => {
  const server = publish('A', 'vA');
  const caches = await conVersionActiva(server);
  (await caches.open('acaplayer-shell-A')).put = sinEspacio;
  await startWorker({ build: 'A', caches, server }).dispatch('install');
  assert.equal(await savedInShell(caches, 'A', 'index.html'), 'index vA');
  assert.equal(await savedInShell(caches, 'A', 'main.dart.js'), 'main vA');
});

test('una versión nueva que no cabe se descarta y sigue la activa', async () => {
  const caches = await conVersionActiva(publish('A', 'vA'));
  (await caches.open('acaplayer-shell-B')).put = sinEspacio;
  const nueva = startWorker({ build: 'B', caches, server: publish('B', 'vB') });
  await assert.rejects(nueva.dispatch('install'), { name: 'QuotaExceededError' });
  assert.deepEqual(await caches.keys(), ['acaplayer-shell-A']);
  assert.equal(await savedInShell(caches, 'A', 'index.html'), 'index vA');
});

test('no se guarda un cascarón con archivos de otra compilación', async () => {
  const caches = await conVersionActiva(publish('A', 'vA'));
  // sw.js y el manifiesto son de B, pero ya se está subiendo la siguiente.
  const server = { ...publish('B', 'vB'), 'main.dart.js': 'main vC' };
  await assert.rejects(startWorker({ build: 'B', caches, server }).dispatch('install'), /main\.dart\.js/);
  assert.deepEqual(await caches.keys(), ['acaplayer-shell-A']);
  assert.equal(await savedInShell(caches, 'A', 'main.dart.js'), 'main vA');
});

test('una instalación interrumpida se completa al reintentarla', async () => {
  const caches = new FakeCaches();
  const aMedias = await caches.open('acaplayer-shell-A');
  await aMedias.put('https://acaplayer.info/app/index.html', new Response('index vA'));
  await startWorker({ build: 'A', caches, server: publish('A', 'vA') }).dispatch('install');
  assert.equal(await savedInShell(caches, 'A', 'main.dart.js'), 'main vA');
});

test('activar una versión no deja sin cascarón a la que se está instalando', async () => {
  const caches = await conVersionActiva(publish('A', 'vA'));
  const enEspera = startWorker({ build: 'B', caches, server: publish('B', 'vB') });
  await enEspera.dispatch('install');
  const siguiente = startWorker({ build: 'C', caches, server: publish('C', 'vC') });
  // «Actualizar» se toca justo entre abrir la caché de C y escribir en ella.
  const open = caches.open.bind(caches);
  caches.open = async (name) => {
    const cache = await open(name);
    if (name === 'acaplayer-shell-C') await enEspera.dispatch('activate');
    return cache;
  };
  await siguiente.dispatch('install');
  caches.open = open;
  assert.deepEqual(await caches.keys(), ['acaplayer-shell-B', 'acaplayer-shell-C']);
  await siguiente.dispatch('activate');
  assert.deepEqual(await caches.keys(), ['acaplayer-shell-C']);
  assert.equal(await savedInShell(caches, 'C', 'index.html'), 'index vC');
});
