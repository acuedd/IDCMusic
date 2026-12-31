<?php
/**
 * Proxy de audio para la versión web de Acaplayer.
 *
 * Google Drive responde 403 a cualquier petición hecha desde la página de otro
 * sitio, así que los cantos alojados allí no suenan en el navegador. La app web
 * los pide aquí (`media.php?id=<id del archivo en Drive>`) y este archivo los
 * trae desde el servidor y los reenvía, tramo a tramo (`Range`), sin guardarlos.
 *
 * Se sube junto a la app (acaplayer.info/app/media.php). Necesita PHP 7.4+ con
 * la extensión cURL.
 *
 * Qué NO hace, a propósito:
 * - No sirve cualquier archivo de Drive: solo los que figuran en el catálogo
 *   de la app (la lista se pide a webservice.php y se guarda unos minutos).
 * - No pide a ningún servidor que elija quien llama: el destino es fijo y las
 *   redirecciones solo se siguen dentro de Google, por HTTPS.
 * - No reenvía nada que no sea audio (ni páginas de aviso ni otros archivos),
 *   y lo envía con cabeceras que impiden usarlo como página o desde otro sitio.
 * - No lee ni escribe archivos del sitio; solo su lista en la carpeta temporal.
 */

declare(strict_types=1);

// El catálogo se pide siempre a este servidor, nunca al que diga la petición.
const CATALOG_URL = 'https://acaplayer.info/webservice.php'
    . '?o=b6009cea-0500-11eb-b265-0242ac130002&f=json&m=am&active=Y&limit_from=0&limit_to=100000';
const UPSTREAM = 'https://drive.usercontent.google.com/download?export=download&id=';
const DRIVE_HOSTS = ['drive.google.com', 'drive.usercontent.google.com', 'docs.google.com'];
const REDIRECT_HOSTS = '/(^|\.)(google\.com|googleusercontent\.com)$/';
const ID_PATTERN = '/^[A-Za-z0-9_-]{10,100}$/';
const FORWARDED = ['content-length', 'content-range', 'last-modified', 'etag'];
const LIST_TTL = 600;     // La lista de cantos vale 10 minutos…
const LIST_RETRY = 60;    // …y un id desconocido la renueva, como mucho, cada minuto.
const MAX_SECONDS = 1800; // Ninguna petición ocupa el servidor más de media hora.
const MAX_HOPS = 3;

@ini_set('display_errors', '0');

function fail(int $status, string $message): void
{
    if (!headers_sent()) {
        http_response_code($status);
        header('Content-Type: text/plain; charset=utf-8');
        header('Cache-Control: no-store');
        header('X-Content-Type-Options: nosniff');
    }
    echo $message;
    exit;
}

/** Id del archivo si [$url] es un enlace de Drive; `null` si no. */
function driveId(string $url): ?string
{
    $parts = parse_url($url);
    if (!is_array($parts) || !in_array(strtolower($parts['host'] ?? ''), DRIVE_HOSTS, true)) {
        return null;
    }
    parse_str($parts['query'] ?? '', $query);
    $id = $query['id'] ?? null;
    if (!is_string($id) && preg_match('#^/file/d/([^/]+)#', $parts['path'] ?? '', $m)) {
        $id = $m[1];
    }
    return is_string($id) && preg_match(ID_PATTERN, $id) ? $id : null;
}

/** Los id de Drive del catálogo, o `null` si no se pudo pedir. */
function catalogIds(): ?array
{
    $ch = curl_init(CATALOG_URL);
    curl_setopt_array($ch, [
        CURLOPT_POST => true,
        CURLOPT_POSTFIELDS => '',
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_FOLLOWLOCATION => false,
        CURLOPT_PROTOCOLS => CURLPROTO_HTTPS,
        CURLOPT_CONNECTTIMEOUT => 10,
        CURLOPT_TIMEOUT => 25,
        CURLOPT_HTTPHEADER => ['X-Requested-With: XMLHttpRequest'],
        CURLOPT_USERAGENT => 'Acaplayer-web-proxy/1.1',
    ]);
    $body = curl_exec($ch);
    $ok = curl_getinfo($ch, CURLINFO_HTTP_CODE) === 200;
    curl_close($ch);
    $data = $ok && is_string($body) ? json_decode($body, true) : null;
    if (!is_array($data) || !is_array($data['resources'] ?? null)) {
        return null;
    }
    $ids = [];
    foreach ($data['resources'] as $song) {
        $id = is_array($song) && is_string($song['path'] ?? null) ? driveId($song['path']) : null;
        if ($id !== null) {
            $ids[$id] = true;
        }
    }
    return array_keys($ids);
}

/** `true` si [$id] es de un canto del catálogo; `null` si no se puede saber. */
function inCatalog(string $id): ?bool
{
    $file = sys_get_temp_dir() . '/acaplayer-media-' . md5(__FILE__) . '.json';
    $saved = is_file($file) ? json_decode((string) @file_get_contents($file), true) : null;
    $known = null;
    if (is_array($saved) && is_int($saved['time'] ?? null) && is_array($saved['ids'] ?? null)) {
        $age = time() - $saved['time'];
        $known = in_array($id, $saved['ids'], true);
        if ($age >= 0 && $age < LIST_TTL && ($known || $age < LIST_RETRY)) {
            return $known;
        }
    }
    $fresh = catalogIds();
    if ($fresh === null) {
        return $known; // Sin catálogo ahora mismo: vale la lista anterior, si la hay.
    }
    // Se escribe aparte y se renombra: nadie lee una lista a medias.
    $tmp = @tempnam(sys_get_temp_dir(), 'aca');
    if ($tmp !== false) {
        if (@file_put_contents($tmp, json_encode(['time' => time(), 'ids' => $fresh])) === false
            || !@rename($tmp, $file)) {
            @unlink($tmp);
        }
    }
    return in_array($id, $fresh, true);
}

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
if ($method !== 'GET' && $method !== 'HEAD') {
    header('Allow: GET, HEAD');
    fail(405, 'Método no permitido');
}

// Las páginas de otros sitios no pasan. No es la única defensa (un programa
// puede omitir la cabecera): la lista de cantos de abajo es la que manda.
$site = $_SERVER['HTTP_SEC_FETCH_SITE'] ?? 'same-origin';
if ($site !== 'same-origin' && $site !== 'none') {
    fail(403, 'Solo para la app');
}

$id = $_GET['id'] ?? '';
if (!is_string($id) || !preg_match(ID_PATTERN, $id)) {
    fail(400, 'Falta el identificador del audio');
}
if (!function_exists('curl_init')) {
    fail(500, 'Falta la extensión cURL de PHP');
}

$allowed = inCatalog($id);
if ($allowed === null) {
    fail(503, 'El catálogo no responde; inténtalo de nuevo');
}
if (!$allowed) {
    fail(404, 'Ese audio no está en el catálogo');
}

$range = $_SERVER['HTTP_RANGE'] ?? '';
if (!is_string($range) || !preg_match('/^bytes=\d*-\d*$/', $range)) {
    $range = '';
}

// Nada de búferes ni compresión: el audio sale según llega.
@ini_set('zlib.output_compression', '0');
@set_time_limit(MAX_SECONDS + 30);
while (ob_get_level() > 0) {
    ob_end_clean();
}

$url = UPSTREAM . $id;
$status = 0;
$error = 0;
$upstream = [];
$started = false;

for ($hop = 0; $hop <= MAX_HOPS; $hop++) {
    $status = 0;
    $upstream = [];
    $ch = curl_init($url);
    curl_setopt_array($ch, [
        CURLOPT_FOLLOWLOCATION => false, // Las redirecciones se revisan una a una, abajo.
        CURLOPT_PROTOCOLS => CURLPROTO_HTTPS,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_SSL_VERIFYHOST => 2,
        CURLOPT_CONNECTTIMEOUT => 10,
        CURLOPT_TIMEOUT => MAX_SECONDS,
        CURLOPT_LOW_SPEED_LIMIT => 1,
        CURLOPT_LOW_SPEED_TIME => 30,
        CURLOPT_NOBODY => $method === 'HEAD',
        CURLOPT_USERAGENT => 'Acaplayer-web-proxy/1.1',
        CURLOPT_HTTPHEADER => $range === '' ? [] : ['Range: ' . $range],
        CURLOPT_HEADERFUNCTION => function ($ch, string $line) use (&$status, &$upstream, &$started): int {
            $text = trim($line);
            if (stripos($text, 'HTTP/') === 0) {
                $status = (int) (explode(' ', $text)[1] ?? 0);
                $upstream = [];
            } elseif ($text === '') {
                // Fin de las cabeceras: aquí se decide si esto es un audio.
                $type = strtolower(trim(explode(';', $upstream['content-type'] ?? '')[0]));
                if ($type === 'application/octet-stream') {
                    $type = 'audio/mpeg';
                }
                if (($status === 200 || $status === 206) && preg_match('#^audio/[a-z0-9.+-]+$#', $type)) {
                    $started = true;
                    http_response_code($status);
                    header('Content-Type: ' . $type);
                    header('Accept-Ranges: bytes');
                    header('Cache-Control: public, max-age=86400');
                    // Es audio y solo audio, y solo para páginas de este sitio.
                    header('X-Content-Type-Options: nosniff');
                    header('Content-Disposition: inline');
                    header("Content-Security-Policy: default-src 'none'; sandbox");
                    header('Cross-Origin-Resource-Policy: same-origin');
                    foreach (FORWARDED as $name) {
                        if (isset($upstream[$name]) && preg_match('#^[\x20-\x7E]{1,200}$#', $upstream[$name])) {
                            header($name . ': ' . $upstream[$name]);
                        }
                    }
                }
            } elseif (strpos($text, ':') !== false) {
                [$name, $value] = explode(':', $text, 2);
                $upstream[strtolower(trim($name))] = trim($value);
            }
            return strlen($line);
        },
        CURLOPT_WRITEFUNCTION => function ($ch, string $chunk) use (&$started): int {
            // Devolver otro tamaño corta la transferencia: lo rechazado no se reenvía.
            if (!$started || connection_aborted()) {
                return 0;
            }
            echo $chunk;
            flush();
            return strlen($chunk);
        },
    ]);
    curl_exec($ch);
    $error = curl_errno($ch);
    curl_close($ch);

    if ($started || $status < 300 || $status >= 400) {
        break;
    }
    // Redirección: solo a Google y solo por HTTPS.
    $next = parse_url($upstream['location'] ?? '');
    if (!is_array($next) || strtolower($next['scheme'] ?? '') !== 'https'
        || isset($next['user']) || isset($next['port'])
        || !preg_match(REDIRECT_HOSTS, strtolower($next['host'] ?? ''))) {
        fail(502, 'Drive no devolvió un audio');
    }
    $url = $upstream['location'];
}

if ($started) {
    exit; // Ya se envió (entero, o cortado porque el oyente cerró).
}
if ($status === 416) {
    http_response_code(416);
    if (isset($upstream['content-range']) && preg_match('#^bytes \*/\d+$#', $upstream['content-range'])) {
        header('Content-Range: ' . $upstream['content-range']);
    }
    exit;
}
if ($status === 404) {
    fail(404, 'Ese audio no existe');
}
if ($status === 0 && $error !== 0) {
    fail(504, 'No se pudo llegar a Drive');
}
fail(502, 'Drive no devolvió un audio');
