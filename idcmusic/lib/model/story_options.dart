/// Opciones del estado con audio (vídeo): dónde va la mascota y cómo se
/// mueve la portada.
library;

/// Esquina de la mascota en la tarjeta del estado.
enum MascotCorner {
  topLeft('top_left', 'Arriba a la izquierda'),
  topRight('top_right', 'Arriba a la derecha'),
  bottomLeft('bottom_left', 'Abajo a la izquierda'),
  bottomRight('bottom_right', 'Abajo a la derecha');

  const MascotCorner(this.key, this.label);

  /// Valor guardado en preferencias.
  final String key;
  final String label;

  bool get isTop => this == topLeft || this == topRight;
  bool get isLeft => this == topLeft || this == bottomLeft;

  /// Clave nula o desconocida: abajo a la derecha, la de siempre.
  static MascotCorner fromKey(String? key) => values.firstWhere((c) => c.key == key, orElse: () => bottomRight);
}

/// Movimiento de la portada en el vídeo.
enum CoverMotion {
  zoom('zoom', 'Acercar'),
  spin('spin', 'Girar'),
  none('none', 'Fija');

  const CoverMotion(this.key, this.label);

  /// Valor guardado en preferencias y enviado al codificador nativo.
  final String key;
  final String label;

  /// Clave nula o desconocida: el acercamiento, el de siempre.
  static CoverMotion fromKey(String? key) => values.firstWhere((m) => m.key == key, orElse: () => zoom);
}
