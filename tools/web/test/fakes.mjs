// Dobles de prueba de Cache Storage, compartidos por los tests de tools/web.
// `offline_core.js` y compañía son scripts clásicos que cuelgan de `self`.
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import vm from 'node:vm';

globalThis.self = globalThis;
const require = createRequire(import.meta.url);

/** Ejecuta un script clásico de idcmusic/web y deja sus globales puestos. */
export function loadWebScript(name) {
  require(fileURLToPath(new URL(`../../../idcmusic/web/${name}`, import.meta.url)));
}

const urlOf = (request) => (typeof request === 'string' ? request : request.url ?? String(request));
const withoutSearch = (url) => url.split('?')[0];

export class FakeCache {
  #entries = new Map();

  async match(request, { ignoreSearch = false } = {}) {
    const wanted = urlOf(request);
    for (const [url, response] of this.#entries) {
      if (url === wanted || (ignoreSearch && withoutSearch(url) === withoutSearch(wanted))) {
        return response.clone();
      }
    }
    return undefined;
  }

  /** Como en el navegador: lee el cuerpo entero y la entrada pasa al final. */
  async put(request, response) {
    const { status, headers } = response;
    const body = await response.blob();
    this.#entries.delete(urlOf(request));
    this.#entries.set(urlOf(request), new Response(body, { status, headers }));
  }

  async delete(request) {
    return this.#entries.delete(urlOf(request));
  }

  async keys() {
    return [...this.#entries.keys()].map((url) => new Request(url));
  }

  get urls() {
    return [...this.#entries.keys()];
  }
}

export class FakeCaches {
  #caches = new Map();

  async open(name) {
    if (!this.#caches.has(name)) this.#caches.set(name, new FakeCache());
    return this.#caches.get(name);
  }

  async has(name) {
    return this.#caches.has(name);
  }

  async delete(name) {
    return this.#caches.delete(name);
  }

  async keys() {
    return [...this.#caches.keys()];
  }
}

/** `fetch` que responde con [respond] y apunta cada petición en `calls`. */
export function fakeFetch(respond) {
  const fetch = async (request, init) => {
    fetch.calls.push({ request, init });
    return respond(urlOf(request));
  };
  fetch.calls = [];
  return fetch;
}

export const sinRed = () => fakeFetch(() => {
  throw new TypeError('Failed to fetch');
});

export const scope = 'https://acaplayer.info/app/';

/**
 * Arranca el `sw.js` real, sellado con [build], contra [caches] y un servidor
 * que publica [server] (ruta → texto). Pide antes `loadWebScript('offline_core.js')`.
 */
export function startWorker({ build, caches, server }) {
  const file = new URL('../../../idcmusic/web/sw.js', import.meta.url);
  const source = readFileSync(file, 'utf8').replace('__BUILD_ID__', build);
  const listeners = {};
  const self = {
    registration: { scope },
    clients: { claim: async () => {} },
    addEventListener: (type, listener) => { listeners[type] = listener; },
  };
  const fetch = async (url) => {
    const path = new URL(url, scope).href.slice(scope.length);
    return new Response(server[path], { status: path in server ? 200 : 404 });
  };
  vm.runInNewContext(source, { self, caches, fetch, AcaOffline: globalThis.AcaOffline, importScripts() {} });
  /** Lanza el evento y espera lo que el worker haya pasado a `waitUntil`. */
  const dispatch = (type) => {
    let done;
    listeners[type]({ waitUntil: (promise) => { done = promise; } });
    return done;
  };
  return { dispatch };
}

export const sha256 = (text) => createHash('sha256').update(text).digest('hex');

/** Archivos publicados de la compilación [build]; [tag] distingue su contenido. */
export function publish(build, tag) {
  const files = { 'index.html': `index ${tag}`, 'main.dart.js': `main ${tag}` };
  const hashes = Object.fromEntries(Object.entries(files).map(([file, text]) => [file, sha256(text)]));
  return { ...files, 'precache-manifest.json': JSON.stringify({ build, files: Object.keys(files), hashes }) };
}

/** Texto de [file] en el cascarón guardado de [build], si lo hay. */
export async function savedInShell(caches, build, file) {
  const name = `acaplayer-shell-${build}`;
  if (!(await caches.has(name))) return undefined;
  return (await (await caches.open(name)).match(scope + file))?.text();
}
