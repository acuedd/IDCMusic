import CoreGraphics
import Foundation
import ImageIO

/// Lo que se anima en el estado con audio (espejo de `StoryAnimation` en
/// Kotlin). Rects `[x, y, ancho, alto]` en px de la tarjeta de 1080×1920, tal
/// como los dan `StoryCard.coverRectFor` / `mascotRectFor`.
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

/// Compone cada fotograma del vídeo: la tarjeta base y, encima, la portada en
/// movimiento y la mascota (espejo de `StoryFrameComposer.kt`).
final class StoryFrameComposer {
  static let width = 1080
  static let height = 1920

  private static let frameMs = 100
  private static let zoom: CGFloat = 0.22
  /// Una vuelta completa del disco cada 8 s.
  private static let spinMs = 8000
  /// Agujero central: 7 % del diámetro (radio relativo al radio).
  private static let hole: CGFloat = 0.07
  private static let ringWidth: CGFloat = 0.012
  private static let discDark = CGColor(srgbRed: 0x14 / 255, green: 0x12 / 255, blue: 0x16 / 255, alpha: 1)
  private static let mascotStepMs = 450

  private let base: CGImage
  private let cover: CGImage?
  private let coverRect: CGRect
  private let coverRadius: CGFloat
  private let spin: Bool
  private let mascotFrames: [CGImage]
  private let mascotRect: CGRect

  init(base: CGImage, animation: StoryAnimation) throws {
    self.base = try StoryFrameComposer.flatten(base, width: StoryFrameComposer.width, height: StoryFrameComposer.height)
    coverRadius = CGFloat(animation.coverRadius)
    spin = animation.coverMotion == "spin"

    // Fija: la portada ya está quieta en la tarjeta base, no hay que redibujarla.
    if animation.coverMotion != "none", let rect = StoryFrameComposer.rect(animation.coverRect),
      let path = animation.cover, let image = StoryFrameComposer.loadImage(path),
      let cropped = StoryFrameComposer.centerCrop(image, aspect: rect.width / rect.height)
    {
      cover = try StoryFrameComposer.flatten(cropped, width: cropped.width, height: cropped.height)
      coverRect = rect
    } else {
      cover = nil
      coverRect = .zero
    }

    if animation.mascot != "none", let rect = StoryFrameComposer.rect(animation.mascotRect) {
      mascotFrames = try animation.mascotFrames.compactMap(StoryFrameComposer.loadImage).map {
        try StoryFrameComposer.flatten($0, width: $0.width, height: $0.height)
      }
      mascotRect = rect
    } else {
      mascotFrames = []
      mascotRect = .zero
    }
  }

  /// Dibuja el fotograma `index` de `total` en un contexto de 1080×1920.
  func draw(into ctx: CGContext, index: Int, total: Int) {
    ctx.saveGState()
    defer { ctx.restoreGState() }
    ctx.interpolationQuality = .medium
    // CoreGraphics tiene el origen abajo: a partir de aquí, px de la tarjeta.
    ctx.translateBy(x: 0, y: CGFloat(StoryFrameComposer.height))
    ctx.scaleBy(x: 1, y: -1)
    drawImage(base, in: CGRect(x: 0, y: 0, width: StoryFrameComposer.width, height: StoryFrameComposer.height), ctx)
    if let cover = cover {
      if spin { drawDisc(cover, index, ctx) } else { drawZoom(cover, index, total, ctx) }
    }
    if !mascotFrames.isEmpty {
      // Los PNG ya traen el recuadro y, en el emblema, su opacidad por fotograma.
      let frame = index * StoryFrameComposer.frameMs / StoryFrameComposer.mascotStepMs % mascotFrames.count
      drawImage(mascotFrames[frame], in: mascotRect, ctx)
    }
  }

  /// Acercamiento lento: de 1× a 1,22× a lo largo del vídeo.
  private func drawZoom(_ image: CGImage, _ index: Int, _ total: Int, _ ctx: CGContext) {
    let t = total > 1 ? CGFloat(index) / CGFloat(total - 1) : 0
    let grow = StoryFrameComposer.zoom * t / 2
    ctx.saveGState()
    let radius = min(coverRadius, min(coverRect.width, coverRect.height) / 2)
    ctx.addPath(CGPath(roundedRect: coverRect, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.clip()
    drawImage(image, in: coverRect.insetBy(dx: -coverRect.width * grow, dy: -coverRect.height * grow), ctx)
    ctx.restoreGState()
  }

  /// Disco: la portada en círculo da vueltas, con aro y agujero.
  private func drawDisc(_ image: CGImage, _ index: Int, _ ctx: CGContext) {
    let center = CGPoint(x: coverRect.midX, y: coverRect.midY)
    let radius = min(coverRect.width, coverRect.height) / 2
    let turn = CGFloat(index * StoryFrameComposer.frameMs % StoryFrameComposer.spinMs) / CGFloat(StoryFrameComposer.spinMs)
    ctx.saveGState()
    ctx.addEllipse(in: circle(center, radius))
    ctx.clip()
    // Con el eje vertical hacia abajo un ángulo positivo gira como las agujas del reloj.
    ctx.translateBy(x: center.x, y: center.y)
    ctx.rotate(by: 2 * .pi * turn)
    ctx.translateBy(x: -center.x, y: -center.y)
    drawImage(image, in: coverRect, ctx)
    ctx.restoreGState()
    let ring = coverRect.width * StoryFrameComposer.ringWidth
    ctx.setStrokeColor(StoryFrameComposer.discDark)
    ctx.setLineWidth(ring)
    ctx.strokeEllipse(in: circle(center, radius - ring / 2))
    ctx.setFillColor(StoryFrameComposer.discDark)
    ctx.fillEllipse(in: circle(center, radius * StoryFrameComposer.hole))
  }

  private func circle(_ center: CGPoint, _ radius: CGFloat) -> CGRect {
    CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
  }

  /// Dibuja derecha una imagen en el contexto ya volteado.
  private func drawImage(_ image: CGImage, in rect: CGRect, _ ctx: CGContext) {
    ctx.saveGState()
    ctx.translateBy(x: rect.minX, y: rect.maxY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.draw(image, in: CGRect(origin: .zero, size: rect.size))
    ctx.restoreGState()
  }

  static func loadImage(_ path: String) -> CGImage? {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(source, 0, nil)
  }

  /// Mapa de bits ya descomprimido en BGRA: si no, el PNG se podría volver a
  /// descomprimir en cada fotograma.
  private static func flatten(_ image: CGImage, width: Int, height: Int) throws -> CGImage {
    guard let ctx = context(data: nil, width: width, height: height, bytesPerRow: 0) else {
      throw StoryError("no hay memoria para componer el vídeo")
    }
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    guard let flat = ctx.makeImage() else { throw StoryError("no hay memoria para componer el vídeo") }
    return flat
  }

  /// Contexto BGRA en sRGB, el formato de los píxeles que recibe el codificador.
  static func context(data: UnsafeMutableRawPointer?, width: Int, height: Int, bytesPerRow: Int) -> CGContext? {
    guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
    return CGContext(
      data: data, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: space,
      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
  }

  /// `nil` si el rect no es válido o cae fuera de la tarjeta.
  private static func rect(_ v: [Int]?) -> CGRect? {
    guard let v = v, v.count == 4, v[2] > 0, v[3] > 0 else { return nil }
    let rect = CGRect(x: v[0], y: v[1], width: v[2], height: v[3])
    return rect.intersects(CGRect(x: 0, y: 0, width: width, height: height)) ? rect : nil
  }

  /// Recorte centrado con proporción `aspect` (como `BoxFit.cover`).
  private static func centerCrop(_ image: CGImage, aspect: CGFloat) -> CGImage? {
    var w = image.width
    var h = Int(CGFloat(w) / aspect)
    if h > image.height {
      h = image.height
      w = Int(CGFloat(h) * aspect)
    }
    return image.cropping(to: CGRect(x: (image.width - w) / 2, y: (image.height - h) / 2, width: w, height: h))
  }
}
