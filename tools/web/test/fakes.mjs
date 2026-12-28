// Dobles de prueba de Cache Storage, compartidos por los tests de tools/web.
// `offline_core.js` y compañía son scripts clásicos que cuelgan de `self`.
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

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
