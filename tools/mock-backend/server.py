#!/usr/bin/env python3
"""Mock del backend de IDC Music (contrato de webservice.php).

Uso:  python3 server.py [puerto]   (por defecto 8787)
Desde el emulador Android la base es http://10.0.2.2:<puerto>;
desde el simulador iOS, http://127.0.0.1:<puerto>.
Lanza la app con:  flutter run --dart-define=API_BASE=http://10.0.2.2:8787

Operaciones (param `o`): se leen de idcmusic/lib/utils/url.dart; aquí solo se
distingue por los filtros recibidos y por una tabla cargada al arrancar.
Parámetros especiales para forzar fallos: `__fail=500`, `__fail=html`, `__fail=invalid`.
"""
import json
import os
import re
import sys
import time
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs

HERE = os.path.dirname(os.path.abspath(__file__))
PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8787


def load_ops():
    src = os.path.join(HERE, "..", "..", "idcmusic", "lib", "utils", "url.dart")
    ops = {}
    try:
        text = open(src, encoding="utf-8").read()
        for name, uuid in re.findall(r'"(songs|collections)":\s*"([0-9a-f-]+)"', text):
            ops[uuid] = name
    except OSError:
        pass
    return ops


OPS = load_ops()

COLLECTIONS = [
    {"id": 9, "name_collection": "Pistas de prueba", "release_date": "2026-12-22",
     "id_Autor": 9, "path_image": "media/cover.png", "fullname": "Tic por segundo"},
    {"id": 1, "name_collection": "Himnos Vol. 1", "release_date": "2019-01-01",
     "id_Autor": 1, "path_image": "media/cover.png", "fullname": "Coro IDC"},
    {"id": 2, "name_collection": "Alabanzas", "release_date": "2020-05-01",
     "id_Autor": 1, "path_image": "media/cover.png", "fullname": "Coro IDC"},
    {"id": 3, "name_collection": "Álbum vacío", "release_date": "2021-01-01",
     "id_Autor": 2, "path_image": "", "fullname": "Invitados"},
]

SONGS = [
    # Pistas sintéticas: tono base + tic cada segundo (doble en múltiplos de 10).
    {"id_resource": 901, "title_resource": "Prueba 20 s · 220 Hz", "fullname": "Tic por segundo",
     "name_collection": "Pistas de prueba", "id_collection": 9, "path": "media/test_20s_220hz.m4a",
     "path_image": "media/cover.png", "duration": "0:20", "sourcetype": "m4a", "active": "Y", "tags": []},
    {"id_resource": 905, "title_resource": "Prueba rota (404)", "fullname": "Tic por segundo",
     "name_collection": "Pistas de prueba", "id_collection": 9, "path": "media/no_existe.m4a",
     "path_image": "media/cover.png", "duration": "0:10", "sourcetype": "m4a", "active": "Y", "tags": []},
    {"id_resource": 902, "title_resource": "Prueba 45 s · 330 Hz", "fullname": "Tic por segundo",
     "name_collection": "Pistas de prueba", "id_collection": 9, "path": "media/test_45s_330hz.m4a",
     "path_image": "media/cover.png", "duration": "0:45", "sourcetype": "m4a", "active": "Y", "tags": []},
    {"id_resource": 903, "title_resource": "Prueba 90 s · 440 Hz", "fullname": "Tic por segundo",
     "name_collection": "Pistas de prueba", "id_collection": 9, "path": "media/test_90s_440hz.m4a",
     "path_image": "media/cover.png", "duration": "1:30", "sourcetype": "m4a", "active": "Y", "tags": []},
    {"id_resource": 101, "title_resource": "Sublime gracia", "fullname": "Coro IDC",
     "name_collection": "Himnos Vol. 1", "id_collection": 1, "path": "media/country.mp3",
     "path_image": "media/cover.png", "duration": "0:30", "sourcetype": "mp3", "active": "Y",
     "tags": [{"id_tag": 1, "name_tag": "himno"}]},
    {"id_resource": 102, "title_resource": "Cuán grande es Él", "fullname": "Coro IDC",
     "name_collection": "Himnos Vol. 1", "id_collection": 1, "path": "media/country_2.mp3",
     "path_image": "media/cover.png", "duration": "0:30", "sourcetype": "mp3", "active": "Y",
     "tags": []},
    {"id_resource": 201, "title_resource": "Alabaré", "fullname": "Coro IDC",
     "name_collection": "Alabanzas", "id_collection": 2, "path": "media/country.mp3",
     "path_image": "", "duration": "0:30", "sourcetype": "mp3", "active": "Y",
     "tags": None},
    {"id_resource": 202, "title_resource": "Pista rota (404)", "fullname": "Coro IDC",
     "name_collection": "Alabanzas", "id_collection": 2, "path": "media/missing.mp3",
     "path_image": "media/cover.png", "duration": "0:30", "sourcetype": "mp3", "active": "Y",
     "tags": []},
]


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *a, **kw):
        super().__init__(*a, directory=HERE, **kw)

    def log_message(self, fmt, *args):
        sys.stderr.write("%s %s\n" % (time.strftime("%H:%M:%S"), fmt % args))

    def _send(self, code, body, ctype="application/json; charset=utf-8"):
        data = body.encode("utf-8") if isinstance(body, str) else body
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_POST(self):
        if not self.path.startswith("/webservice.php"):
            return self._send(404, '{"valido":0,"razon":"ruta"}')
        n = int(self.headers.get("Content-Length") or 0)
        form = {k: v[0] for k, v in parse_qs(self.rfile.read(n).decode()).items()}
        self.log_message("POST webservice.php %s", json.dumps(form, ensure_ascii=False))

        fail = form.get("__fail")
        if fail == "500":
            return self._send(500, "boom", "text/plain")
        if fail == "html":
            return self._send(200, "<html>One moment, please...</html>", "text/html")
        if fail == "invalid":
            return self._send(200, '{"valido":0,"razon":"Operación inválida\\n(detalle)"}')
        if fail == "slow":
            time.sleep(20)

        op = OPS.get(form.get("o", ""), None)
        if op is None:
            # Sin url.dart a mano: inferimos por filtros.
            op = "collections" if any(k in form for k in ("releaseDate", "lowerReleaseDate")) \
                or form.get("f") == "json" and "active" not in form else "songs"

        if op == "collections":
            items = COLLECTIONS
            q = form.get("nameCollection")
            if q:
                items = [c for c in items if q.lower() in c["name_collection"].lower()]
            return self._send(200, json.dumps({"valido": 1, "razon": "", "detailCollections": items}))

        items = SONGS
        if "idCollection" in form:
            items = [s for s in items if str(s["id_collection"]) == form["idCollection"]]
        q = form.get("titleResource")
        if q:
            items = [s for s in items if q.lower() in s["title_resource"].lower()]
        return self._send(200, json.dumps({"valido": 1, "razon": "", "resources": items}))


if __name__ == "__main__":
    print(f"mock backend en http://0.0.0.0:{PORT}  (ops conocidas: {len(OPS)})")
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
