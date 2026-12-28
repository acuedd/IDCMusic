import assert from 'node:assert/strict';
import { test } from 'node:test';

import { FakeCaches, fakeFetch, loadWebScript, sinRed } from './fakes.mjs';

loadWebScript('offline_core.js');
loadWebScript('offline_audio.js');
const { parseRange, handleAudio } = globalThis.AcaOffline;

const url = 'https://acaplayer.info/audio/1.mp3';
const bytes = Uint8Array.from({ length: 1000 }, (_, i) => i % 251);
const pedir = (range) => new Request(url, range ? { headers: { Range: range } } : {});

async function conAudio() {
  const caches = new FakeCaches();
  await (await caches.open('acaplayer-audio-v1')).put(url, new Response(bytes, { headers: { 'Content-Type': 'audio/mpeg' } }));
  return caches;
}

test('parseRange interpreta los tramos de un archivo de 1000 bytes', () => {
  const casos = {
    'bytes=0-99': { start: 0, end: 99 },
    'bytes=100-': { start: 100, end: 999 },
    'bytes=-50': { start: 950, end: 999 },
    'bytes=-5000': { start: 0, end: 999 },
    'bytes=900-1500': { start: 900, end: 999 },
    'bytes=1000-': { unsatisfiable: true },
    'bytes=-0': { unsatisfiable: true },
    abc: null,
    'bytes=-': null,
    'bytes=20-10': null,
    'bytes=0-9,20-29': null,
  };
  for (const [header, tramo] of Object.entries(casos)) assert.deepEqual(parseRange(header, 1000), tramo, header);
  assert.equal(parseRange(null, 1000), null);
});

test('un audio guardado responde el tramo pedido con 206', async () => {
  const fetch = sinRed();
  const response = await handleAudio(pedir('bytes=100-199'), { caches: await conAudio(), fetch });
  assert.equal(response.status, 206);
  assert.equal(response.headers.get('Content-Range'), 'bytes 100-199/1000');
  assert.equal(response.headers.get('Accept-Ranges'), 'bytes');
  assert.equal(response.headers.get('Content-Length'), '100');
  assert.equal(response.headers.get('Content-Type'), 'audio/mpeg');
  assert.deepEqual(new Uint8Array(await response.arrayBuffer()), bytes.slice(100, 200));
  assert.equal(fetch.calls.length, 0);
});

test('sin Range, un audio guardado se responde completo con 200', async () => {
  const response = await handleAudio(pedir(), { caches: await conAudio(), fetch: sinRed() });
  assert.equal(response.status, 200);
  assert.equal(response.headers.get('Content-Length'), '1000');
  assert.equal(response.headers.get('Content-Type'), 'audio/mpeg');
  assert.equal(response.headers.get('Accept-Ranges'), 'bytes');
  assert.deepEqual(new Uint8Array(await response.arrayBuffer()), bytes);
});

test('un tramo fuera del archivo se responde con 416', async () => {
  const response = await handleAudio(pedir('bytes=1000-'), { caches: await conAudio(), fetch: sinRed() });
  assert.equal(response.status, 416);
  assert.equal(response.headers.get('Content-Range'), 'bytes */1000');
});

test('un audio no guardado va a la red tal cual y no se guarda', async () => {
  const caches = new FakeCaches();
  const fetch = fakeFetch(() => new Response('red'));
  const request = pedir('bytes=0-');
  assert.equal(await (await handleAudio(request, { caches, fetch })).text(), 'red');
  assert.equal(fetch.calls.length, 1);
  assert.equal(fetch.calls[0].request, request);
  assert.deepEqual((await caches.open('acaplayer-audio-v1')).urls, []);
});

test('la clave es la URL exacta: otros parámetros son otro audio', async () => {
  const fetch = fakeFetch(() => new Response('red'));
  await handleAudio(new Request(`${url}?v=2`), { caches: await conAudio(), fetch });
  assert.equal(fetch.calls.length, 1);
});
