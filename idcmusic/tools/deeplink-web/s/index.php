<?php
// Página de aterrizaje de https://acaplayer.info/s/<id> y de las listas
// https://acaplayer.info/s/<id1>,<id2>,…?l=<nombre>.
// Si Acaplayer está instalada, Android abre la app sin pasar por aquí
// (App Links). Si no, esta página intenta abrirla por el esquema
// acaplayer:// y, si no responde, lleva a la tienda.
$id = isset($_GET['id']) ? preg_replace('/[^A-Za-z0-9_,-]/', '', $_GET['id']) : '';
$name = isset($_GET['l']) ? mb_substr(trim((string) $_GET['l']), 0, 40) : '';
// El nombre de la lista viaja hasta la app sin cambios.
$query = $name !== '' ? '?l=' . rawurlencode($name) : '';
$play = 'https://play.google.com/store/apps/details?id=gt.com.acuedd.idcmusic';
$ios  = 'https://apps.apple.com/gt/app/acapella-music-idc/id1564129767';
$deep = 'acaplayer://s/' . $id . $query;
$intent = 'intent://s/' . $id . $query . '#Intent;scheme=acaplayer;package=gt.com.acuedd.idcmusic;S.browser_fallback_url=' . rawurlencode($play) . ';end';
?>
<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Acaplayer</title>
<meta property="og:title" content="Escúchala en Acaplayer">
<meta property="og:description" content="Música cristiana a capela, sin cuenta y sin anuncios.">
<style>
  body{margin:0;font-family:system-ui,sans-serif;background:#fdf6f0;color:#222;display:flex;min-height:100vh;align-items:center;justify-content:center;text-align:center}
  main{padding:32px;max-width:420px}
  h1{color:#f26b1d;margin:0 0 8px}
  p{margin:0 0 24px;color:#555}
  a.btn{display:block;padding:14px 20px;border-radius:999px;text-decoration:none;font-weight:600;margin:10px 0}
  .primary{background:#f26b1d;color:#fff}
  .secondary{background:#fbe3d4;color:#9a3c05}
</style>
</head>
<body>
<main>
  <h1>Acaplayer</h1>
  <p>Te compartieron una canción. Ábrela en la app para escucharla.</p>
  <?php if ($id !== ''): ?>
  <a class="btn primary" id="open" href="<?= htmlspecialchars($intent) ?>">Abrir en Acaplayer</a>
  <?php endif; ?>
  <a class="btn secondary" href="<?= $play ?>">Descargar para Android</a>
  <a class="btn secondary" href="<?= $ios ?>">Descargar para iPhone</a>
</main>
<script>
(function(){
  var ua = navigator.userAgent || '';
  var id = <?= json_encode($id) ?>;
  if (!id) return;
  if (/Android/i.test(ua)) {
    // Chrome en Android entiende intent://; otros navegadores prueban el esquema.
    var isChrome = /Chrome/i.test(ua) && !/EdgA|OPR|SamsungBrowser/i.test(ua);
    if (!isChrome) {
      var t = setTimeout(function(){ location.href = <?= json_encode($play) ?>; }, 1500);
      location.href = <?= json_encode($deep) ?>;
      window.addEventListener('pagehide', function(){ clearTimeout(t); });
    }
  }
})();
</script>
</body>
</html>
