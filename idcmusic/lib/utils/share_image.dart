/// Tipo MIME de una imagen según la extensión de su ruta; JPEG si no se
/// reconoce, que es lo que sirven las portadas del catálogo.
String imageMimeFor(String path) {
  final dot = path.lastIndexOf('.');
  final ext = dot < 0 ? '' : path.substring(dot + 1).toLowerCase();
  return switch (ext) {
    'png' => 'image/png',
    'webp' => 'image/webp',
    'gif' => 'image/gif',
    _ => 'image/jpeg',
  };
}
