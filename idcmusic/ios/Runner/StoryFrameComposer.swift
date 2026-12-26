import CoreGraphics

/// Lo que se anima en el estado con audio (espejo de `StoryAnimation` en
/// Kotlin). Rects `[x, y, ancho, alto]` en px de la tarjeta de 1080×1920.
struct StoryAnimation {
  let cover: String?
  let coverRect: [Int]?
  let coverRadius: Int
  let mascot: String
  let mascotRect: [Int]?
  /// `zoom` (acercamiento), `spin` (gira como un disco) o `none` (fija).
  let coverMotion: String
  /// PNG de la mascota ya pintados por Dart, en orden.
  let mascotFrames: [String]
}
