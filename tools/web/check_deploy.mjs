#!/usr/bin/env node
// Comprueba una publicación: descarga cada archivo del manifiesto y compara su
// huella. Si una no coincide, los navegadores no instalarían esa versión.
// Uso: node tools/web/check_deploy.mjs https://acaplayer.info/app/
import { createHash } from 'node:crypto';

const base = (process.argv[2] ?? '').replace(/\/?$/, '/');
if (!/^https?:\/\//.test(base)) {
  console.error('Uso: node tools/web/check_deploy.mjs https://dominio/app/');
  process.exit(2);
}

// Los que deben pedirse siempre al servidor para que una versión nueva se note.
const NO_CACHE = ['sw.js', 'precache-manifest.json', 'index.html', 'flutter_bootstrap.js', 'main.dart.js'];

const get = (path) => fetch(base + path, { cache: 'no-store' });

const manifest = await (await get('precache-manifest.json')).json();
const sw = await (await get('sw.js')).text();
console.log(`Compilación publicada: ${manifest.build} (${manifest.files.length} archivos)`);

let bad = 0;
if (!sw.includes(manifest.build)) {
  bad++;
  console.log('✗ sw.js no lleva el identificador del manifiesto: subida a medias');
}
for (const file of manifest.files) {
  const res = await get(file);
  const body = Buffer.from(await res.arrayBuffer());
  const hash = createHash('sha256').update(body).digest('hex');
  if (res.ok && hash === manifest.hashes[file]) continue;
  if (res.ok && file === 'index.html') {
    // La app la guarda tal como llega: no impide instalar.
    console.log('! index.html: el servidor le añade o cambia algo (no impide instalar)');
    continue;
  }
  bad++;
  console.log(`✗ ${file}: ${res.ok ? 'el contenido no coincide con su huella' : 'HTTP ' + res.status}`);
}
for (const file of NO_CACHE) {
  const cc = (await get(file)).headers.get('cache-control') ?? '';
  if (!/no-cache|no-store|max-age=0/.test(cc)) {
    console.log(`! ${file}: Cache-Control «${cc || 'sin cabecera'}»; debería ser no-cache`);
  }
}
console.log(bad ? `${bad} problema(s): esta publicación no se instalará.` : 'Todo coincide.');
process.exit(bad ? 1 : 0);
