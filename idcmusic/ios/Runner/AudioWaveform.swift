import AVFoundation

/// Fallo del estado con vídeo; el mensaje llega tal cual a Dart por el canal.
struct StoryError: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

/// Audio local abierto con AVFoundation.
///
/// Las descargas se guardan sin extensión (`<documentos>/<id del canto>`) y
/// `AVURLAsset` decide el formato por ella: sin extensión no encuentra ninguna
/// pista. En ese caso se abre por un enlace simbólico temporal con la extensión
/// que dicen los primeros bytes; [close] lo borra.
final class StoryAudioFile {
  let asset: AVURLAsset
  let track: AVAssetTrack
  private let link: URL?

  init(path: String) throws {
    guard FileManager.default.fileExists(atPath: path) else { throw StoryError("no existe el archivo de audio") }
    let source = URL(fileURLWithPath: path)
    // Con tiempos precisos el tramo de un MP3 de tasa variable empieza donde se eligió.
    let options = [AVURLAssetPreferPreciseDurationAndTimingKey: true]
    let direct = AVURLAsset(url: source, options: options)
    if let track = direct.tracks(withMediaType: .audio).first {
      asset = direct
      self.track = track
      link = nil
      return
    }
    guard let ext = StoryAudioFile.sniffExtension(source) else { throw StoryError("el archivo no tiene pista de audio") }
    let alias = FileManager.default.temporaryDirectory.appendingPathComponent("estado_\(UUID().uuidString).\(ext)")
    try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: source)
    let aliased = AVURLAsset(url: alias, options: options)
    guard let track = aliased.tracks(withMediaType: .audio).first else {
      try? FileManager.default.removeItem(at: alias)
      throw StoryError("el archivo no tiene pista de audio")
    }
    asset = aliased
    self.track = track
    link = alias
  }

  func close() {
    if let link = link { try? FileManager.default.removeItem(at: link) }
  }

  /// Extensión según la firma del archivo; `nil` si no se reconoce.
  private static func sniffExtension(_ url: URL) -> String? {
    guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
    defer { handle.closeFile() }
    let head = [UInt8](handle.readData(ofLength: 12))
    guard head.count == 12 else { return nil }
    if head[0...2].elementsEqual("ID3".utf8) { return "mp3" }
    if head[4...7].elementsEqual("ftyp".utf8) { return "m4a" }
    if head[0...3].elementsEqual("RIFF".utf8) { return "wav" }
    if head[0] == 0xFF {
      // ADTS (AAC suelto) y MP3 comparten el sincronismo; ADTS lleva la capa a cero.
      if head[1] & 0xF6 == 0xF0 { return "aac" }
      if head[1] & 0xE0 == 0xE0 { return "mp3" }
    }
    return nil
  }
}

/// Forma de onda de un archivo de audio para el selector de fragmento del
/// estado (espejo de `AudioWaveform.kt`): RMS de cada uno de `buckets` tramos
/// iguales de la duración, normalizado al mayor (0...1). Bloquea: llamarlo
/// fuera del hilo principal.
enum AudioWaveform {
  static func compute(path: String, buckets: Int) throws -> [Double] {
    guard buckets > 0 else { throw StoryError("buckets debe ser positivo") }
    let file = try StoryAudioFile(path: path)
    defer { file.close() }
    let duration = file.asset.duration.seconds
    guard duration.isFinite, duration > 0 else { throw StoryError("duración desconocida") }

    let reader = try AVAssetReader(asset: file.asset)
    let output = AVAssetReaderTrackOutput(track: file.track, outputSettings: [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVNumberOfChannelsKey: 1,
      AVLinearPCMBitDepthKey: 16,
      AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsNonInterleaved: false,
    ])
    output.alwaysCopiesSampleData = false
    guard reader.canAdd(output) else { throw StoryError("PCM no soportado") }
    reader.add(output)
    guard reader.startReading() else { throw reader.error ?? StoryError("no se pudo decodificar el audio") }

    var sums = [Double](repeating: 0, count: buckets)
    var counts = [Int](repeating: 0, count: buckets)
    var samples = [Int16]()
    while let buffer = output.copyNextSampleBuffer() {
      try autoreleasepool {
        guard let block = CMSampleBufferGetDataBuffer(buffer),
          let format = CMSampleBufferGetFormatDescription(buffer),
          let rate = CMAudioFormatDescriptionGetStreamBasicDescription(format)?.pointee.mSampleRate, rate > 0
        else { return }
        let count = CMBlockBufferGetDataLength(block) / MemoryLayout<Int16>.size
        guard count > 0 else { return }
        if samples.count < count { samples = [Int16](repeating: 0, count: count) }
        let status = CMBlockBufferCopyDataBytes(
          block, atOffset: 0, dataLength: count * MemoryLayout<Int16>.size, destination: &samples)
        guard status == kCMBlockBufferNoErr else { throw StoryError("no se pudo leer el audio") }
        let start = CMSampleBufferGetPresentationTimeStamp(buffer).seconds
        for i in 0..<count {
          let position = (start + Double(i) / rate) / duration * Double(buckets)
          let bucket = min(max(Int(position), 0), buckets - 1)
          let value = Double(samples[i]) / 32768
          sums[bucket] += value * value
          counts[bucket] += 1
        }
      }
    }
    guard reader.status == .completed else { throw reader.error ?? StoryError("no se pudo decodificar el audio") }

    let rms = zip(sums, counts).map { $1 == 0 ? 0 : ($0 / Double($1)).squareRoot() }
    let peak = rms.max() ?? 0
    return rms.map { peak > 0 ? $0 / peak : 0 }
  }
}
