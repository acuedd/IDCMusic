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
 * la extensión cURL. Solo sirve audio: cualquier otra respuesta de Drive (una
 * página de aviso, un archivo que no es audio) se rechaza con 502.
 */

declare(strict_types=1);

const UPSTREAM = 'https://drive.usercontent.google.com/download?export=download&id=';
const FORWARDED = ['content-length', 'content-range', 'last-modified', 'etag'];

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

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
if ($method !== 'GET' && $method !== 'HEAD') {
    header('Allow: GET, HEAD');
    fail(405, 'Método no permitido');
}

// Solo la propia app: una página de otro sitio no puede usar este servidor
// para sacar archivos de Drive. Los navegadores sin esta cabecera pasan.
$site = $_SERVER['HTTP_SEC_FETCH_SITE'] ?? 'same-origin';
if ($site !== 'same-origin' && $site !== 'none') {
    fail(403, 'Solo para la app');
}

$id = $_GET['id'] ?? '';
if (!is_string($id) || !preg_match('/^[A-Za-z0-9_-]{10,100}$/', $id)) {
    fail(400, 'Falta el identificador del audio');
}
if (!function_exists('curl_init')) {
    fail(500, 'Falta la extensión cURL de PHP');
}

$range = $_SERVER['HTTP_RANGE'] ?? '';
if ($range !== '' && !preg_match('/^bytes=\d*-\d*$/', $range)) {
    $range = '';
}

// Nada de búferes ni compresión: el audio sale según llega.
@ini_set('zlib.output_compression', '0');
@set_time_limit(0);
while (ob_get_level() > 0) {
    ob_end_clean();
}

$status = 0;
$upstream = [];
$accepted = false;
$started = false;

$ch = curl_init(UPSTREAM . $id);
curl_setopt_array($ch, [
    CURLOPT_FOLLOWLOCATION => true,
    CURLOPT_MAXREDIRS => 5,
    CURLOPT_PROTOCOLS => CURLPROTO_HTTPS,
    CURLOPT_REDIR_PROTOCOLS => CURLPROTO_HTTPS,
    CURLOPT_CONNECTTIMEOUT => 10,
    CURLOPT_LOW_SPEED_LIMIT => 1,
    CURLOPT_LOW_SPEED_TIME => 30,
    CURLOPT_NOBODY => $method === 'HEAD',
    CURLOPT_USERAGENT => 'Acaplayer-web-proxy/1.0',
    CURLOPT_HTTPHEADER => $range === '' ? [] : ['Range: ' . $range],
    CURLOPT_HEADERFUNCTION => function ($ch, string $line) use (&$status, &$upstream, &$accepted, &$started): int {
        $text = trim($line);
        if (stripos($text, 'HTTP/') === 0) {
            // Empieza una respuesta (también tras cada redirección).
            $status = (int) (explode(' ', $text)[1] ?? 0);
            $upstream = [];
        } elseif ($text === '') {
            // Fin de las cabeceras: aquí se decide si esto es un audio.
            $type = strtolower(trim(explode(';', $upstream['content-type'] ?? '')[0]));
            if ($type === 'application/octet-stream') {
                $type = 'audio/mpeg';
            }
            if (($status === 200 || $status === 206) && strpos($type, 'audio/') === 0) {
                $accepted = true;
                $started = true;
                http_response_code($status);
                header('Content-Type: ' . $type);
                header('Accept-Ranges: bytes');
                header('Cache-Control: public, max-age=86400');
                header('X-Content-Type-Options: nosniff');
                foreach (FORWARDED as $name) {
                    if (isset($upstream[$name])) {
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
    CURLOPT_WRITEFUNCTION => function ($ch, string $chunk) use (&$accepted): int {
        // Devolver otro tamaño corta la transferencia: lo rechazado no se reenvía.
        if (!$accepted || connection_aborted()) {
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

if ($started) {
    exit; // Ya se envió (entero, o cortado porque el oyente cerró).
}
if ($status === 416) {
    http_response_code(416);
    if (isset($upstream['content-range'])) {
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
