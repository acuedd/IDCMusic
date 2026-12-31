/// Audios alojados en Google Drive.
///
/// Drive responde 403 a cualquier petición hecha desde la página de otro sitio,
/// así que en el navegador esos audios no suenan ni se pueden guardar. La
/// versión web los pide a `media.php`, que vive junto a la app y los trae desde
/// el servidor (ver `web/media.php`).
library;

const _driveHosts = {'drive.google.com', 'drive.usercontent.google.com', 'docs.google.com'};
final _fileId = RegExp(r'^[A-Za-z0-9_-]{10,100}$');
final _filePath = RegExp(r'^/file/d/([^/]+)');

/// Identificador del archivo si [url] es un enlace de Drive; `null` si no.
String? driveFileId(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || !_driveHosts.contains(uri.host.toLowerCase())) return null;
  final id = uri.queryParameters['id'] ?? _filePath.firstMatch(uri.path)?.group(1) ?? '';
  return _fileId.hasMatch(id) ? id : null;
}

/// [url] por el [proxy] si es de Drive; tal cual si no.
String proxiedAudioUrl(String url, Uri proxy) {
  final id = driveFileId(url);
  return id == null ? url : '${proxy.replace(queryParameters: {'id': id})}';
}
