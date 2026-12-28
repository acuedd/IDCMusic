// Audios descargados: el service worker los responde desde Cache Storage, por
// tramos, y el reproductor no nota la diferencia con la red. Amplía
// `AcaOffline` (offline_core.js).
(() => {
  const AUDIO_CACHE = 'acaplayer-audio-v1';

  /**
   * Tramo de una cabecera `Range` sobre [size] bytes: `{start, end}`,
   * `{unsatisfiable: true}`, o `null` si se responde el archivo completo (sin
   * cabecera, inválida o con varios tramos).
   */
  function parseRange(header, size) {
    const match = /^bytes=(\d*)-(\d*)$/.exec(header?.trim() ?? '');
    if (!match || (match[1] === '' && match[2] === '')) return null;
    const last = size - 1;
    if (match[1] === '') {
      const count = Number(match[2]);
      if (count === 0 || size === 0) return { unsatisfiable: true };
      return { start: Math.max(0, size - count), end: last };
    }
    const start = Number(match[1]);
    const end = match[2] === '' ? last : Number(match[2]);
    if (match[2] !== '' && end < start) return null;
    if (start >= size) return { unsatisfiable: true };
    return { start, end: Math.min(end, last) };
  }

  /** Lo descargado sale de la caché; lo demás va a la red y no se guarda. */
  async function handleAudio(request, { caches, fetch }) {
    // `has` antes de `open`, que crearía la caché.
    const saved = (await caches.has(AUDIO_CACHE)) && (await (await caches.open(AUDIO_CACHE)).match(request.url));
    if (!saved) return fetch(request);

    const blob = await saved.blob();
    const headers = {
      'Accept-Ranges': 'bytes',
      'Content-Type': saved.headers.get('Content-Type') ?? 'audio/mpeg',
    };
    const range = parseRange(request.headers.get('Range'), blob.size);
    if (!range) {
      return new Response(blob, { headers: { ...headers, 'Content-Length': `${blob.size}` } });
    }
    if (range.unsatisfiable) {
      return new Response(null, { status: 416, headers: { 'Content-Range': `bytes */${blob.size}` } });
    }
    const { start, end } = range;
    return new Response(blob.slice(start, end + 1), {
      status: 206,
      headers: {
        ...headers,
        'Content-Length': `${end - start + 1}`,
        'Content-Range': `bytes ${start}-${end}/${blob.size}`,
      },
    });
  }

  Object.assign(self.AcaOffline, { parseRange, handleAudio });
})();
