import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';

import { buildManifest } from '../gen_precache.mjs';
import { sha256 } from './fakes.mjs';

function carpeta(t, files) {
  const dir = mkdtempSync(join(tmpdir(), 'precache-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  for (const [path, text] of Object.entries(files)) {
    mkdirSync(join(dir, path, '..'), { recursive: true });
    writeFileSync(join(dir, path), text);
  }
  return dir;
}

const compilacion = {
  'index.html': '<html>',
  'main.dart.js': 'main()',
  'main.dart.js.map': '{}',
  'sw.js': 'sw',
  'canvaskit/canvaskit.wasm': 'wasm',
};

test('el manifiesto lista el cascarón y deja fuera sw.js y los mapas', (t) => {
  const { build, files } = buildManifest(carpeta(t, compilacion));
  assert.deepEqual(files, ['canvaskit/canvaskit.wasm', 'index.html', 'main.dart.js']);
  assert.match(build, /^[0-9a-f]{12}$/);
});

test('el identificador cambia si cambia un archivo del cascarón o sw.js, y solo entonces', (t) => {
  const { build } = buildManifest(carpeta(t, compilacion));
  assert.equal(buildManifest(carpeta(t, compilacion)).build, build);
  assert.equal(buildManifest(carpeta(t, { ...compilacion, 'main.dart.js.map': '{1}' })).build, build);
  assert.notEqual(buildManifest(carpeta(t, { ...compilacion, 'sw.js': 'otro' })).build, build);
  assert.notEqual(buildManifest(carpeta(t, { ...compilacion, 'main.dart.js': 'main(1)' })).build, build);
});

test('el manifiesto lleva la huella de cada archivo de la lista', (t) => {
  assert.deepEqual(buildManifest(carpeta(t, compilacion)).hashes, {
    'canvaskit/canvaskit.wasm': sha256('wasm'),
    'index.html': sha256('<html>'),
    'main.dart.js': sha256('main()'),
  });
});

test('no lista su propio manifiesto, version.json, el service worker de Flutter ni archivos ocultos', (t) => {
  const { files } = buildManifest(carpeta(t, {
    'index.html': '<html>',
    'precache-manifest.json': '{}',
    'version.json': '{}',
    'flutter_service_worker.js': '',
    '.last_build_id': 'x',
  }));
  assert.deepEqual(files, ['index.html']);
});

test('de los motores de dibujo solo entran los que usa la compilación', (t) => {
  const { files } = buildManifest(carpeta(t, {
    'canvaskit/canvaskit.wasm': '',
    'canvaskit/canvaskit.js.symbols': '',
    'canvaskit/chromium/canvaskit.wasm': '',
    'canvaskit/skwasm.wasm': '',
    'canvaskit/skwasm_heavy.js': '',
    'canvaskit/wimp.wasm': '',
    'canvaskit/webparagraph/canvaskit.wasm': '',
  }));
  assert.deepEqual(files, ['canvaskit/canvaskit.wasm', 'canvaskit/chromium/canvaskit.wasm']);
});

test('media.php no entra en el cascarón: sin `id` responde 400 y no se instalaría', (t) => {
  const { files } = buildManifest(carpeta(t, { ...compilacion, 'media.php': '<?php' }));
  assert.ok(!files.includes('media.php'));
});
