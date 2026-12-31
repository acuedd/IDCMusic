// Genera `precache-manifest.json`: los archivos que el service worker guarda
// para abrir la web sin conexión. Uso: node gen_precache.mjs <carpeta>
import { createHash } from 'node:crypto';
import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join, relative, sep } from 'node:path';
import { pathToFileURL } from 'node:url';

const OUTPUT = 'precache-manifest.json';
// `media.php` es el proxy de audio: no es cascarón y sin `id` responde 400.
const EXCLUDED = new Set(['sw.js', OUTPUT, 'version.json', 'flutter_service_worker.js', 'media.php']);

// Motores que la compilación con dart2js no carga (y símbolos de depuración):
// 24 MB menos en la primera visita. Con `--wasm` harían falta los skwasm.
const UNUSED = /^canvaskit\/(skwasm|wimp|webparagraph\/)|\.js\.symbols$/;

// Los ocultos (`.last_build_id`) no se suben o el servidor los niega, y un solo
// archivo que falte impide instalar el cascarón.
const included = (file) =>
  !EXCLUDED.has(file) && !file.endsWith('.map') && !UNUSED.test(file) &&
  !file.split('/').some((part) => part.startsWith('.'));

/**
 * `{build, files, hashes}` de [dir]. `hashes` es el SHA-256 de cada archivo y
 * `build` resume rutas y contenidos. También cuenta `sw.js` (la plantilla sin
 * sellar): con otro service worker, otra caché.
 */
export function buildManifest(dir) {
  const files = readdirSync(dir, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile())
    .map((entry) => relative(dir, join(entry.parentPath, entry.name)).split(sep).join('/'))
    .filter(included)
    .sort();
  const read = (file) => readFileSync(join(dir, file));
  const hashes = Object.fromEntries(
    files.map((file) => [file, createHash('sha256').update(read(file)).digest('hex')]),
  );
  const hash = createHash('sha256');
  const hashed = existsSync(join(dir, 'sw.js')) ? [...files, 'sw.js'] : files;
  for (const file of hashed) hash.update(file).update('\0').update(read(file));
  return { build: hash.digest('hex').slice(0, 12), files, hashes };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const dir = process.argv[2];
  if (!dir) throw new Error('Uso: node gen_precache.mjs <carpeta>');
  const manifest = buildManifest(dir);
  writeFileSync(join(dir, OUTPUT), `${JSON.stringify(manifest, null, 1)}\n`);
  console.log(manifest.build);
}
