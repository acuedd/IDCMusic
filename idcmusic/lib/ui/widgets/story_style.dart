/// Estilos de la tarjeta de estado (ver el mockup de la spec
/// `compartir-estado`).
enum StoryStyle {
  dark('Oscuro'),
  light('Claro'),
  lyrics('Con letra'),
  devotional('Devocional');

  const StoryStyle(this.label);
  final String label;

  /// Se puede elegir la esquina de la mascota; en [devotional] va siempre
  /// abajo a la derecha, donde la plantilla le reserva el sitio.
  bool get mascotMovable => this != devotional;
}

/// Lo que [StoryStyle.devotional] pinta además del canto.
class DevotionalText {
  const DevotionalText(this.text, this.source, this.line, {this.date = ''});

  final String text;

  /// Referencia del versículo, p. ej. «Salmos 23:1».
  final String source;

  /// Una frase de la reflexión; vacía si no hay.
  final String line;

  /// Fecha ya formateada para la cabecera, p. ej. «25 DIC».
  final String date;
}
