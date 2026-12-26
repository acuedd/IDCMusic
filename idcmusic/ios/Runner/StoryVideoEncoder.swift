import Foundation

/// Crea el MP4 del estado con audio.
enum StoryVideoEncoder {
  static func encode(
    png: String, audio: String, startMs: Int64, durationMs: Int64, out: String, animation: StoryAnimation
  ) throws -> String {
    throw StoryError("sin codificador")
  }
}
