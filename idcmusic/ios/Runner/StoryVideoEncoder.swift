import AVFoundation

/// Crea el MP4 del estado con audio (espejo de `StoryVideoEncoder.kt`): la
/// tarjeta animada en H.264 1080×1920 a 10 fps y un tramo del canto en AAC, con
/// un solo `AVAssetWriter`. Bloquea el hilo que lo llama: nunca el principal.
enum StoryVideoEncoder {
  private static let fps: Int32 = 10
  private static let videoBitrate = 4_000_000
  private static let audioBitrate = 128_000
  private static let deadlineSeconds: TimeInterval = 90
  /// Todo el audio se lleva a esta frecuencia en estéreo: AAC a 128 kbps no es
  /// válido para mono o frecuencias bajas y `AVAssetWriterInput` no lanza un
  /// error recuperable, cierra la app.
  private static let sampleRate = 44_100
  private static let channels = 2

  static func encode(
    png: String, audio: String, startMs: Int64, durationMs: Int64, out: String, animation: StoryAnimation
  ) throws -> String {
    guard durationMs > 0 else { throw StoryError("duración inválida") }
    let target = URL(fileURLWithPath: out)
    try? FileManager.default.removeItem(at: target)
    guard let card = StoryFrameComposer.loadImage(png) else { throw StoryError("no se pudo leer la tarjeta") }
    let deadline = Date(timeIntervalSinceNow: deadlineSeconds)
    do {
      let clip = try readAudio(audio, startMs: startMs, durationMs: durationMs, deadline: deadline)
      let composer = try StoryFrameComposer(base: card, animation: animation)
      try write(clip, composer, to: target, deadline: deadline)
      return out
    } catch {
      try? FileManager.default.removeItem(at: target)
      throw error
    }
  }

  // MARK: - Audio

  /// Tramo del canto en PCM, con los tiempos del archivo original.
  private struct Clip {
    let buffers: [CMSampleBuffer]
    let start: CMTime
    let end: CMTime
  }

  /// Decodifica el tramo completo en memoria (20 s son unos 3,5 MB): hay que
  /// conocer su duración real antes de saber cuántos fotogramas lleva el vídeo.
  private static func readAudio(_ path: String, startMs: Int64, durationMs: Int64, deadline: Date) throws -> Clip {
    let file = try StoryAudioFile(path: path)
    defer { file.close() }
    let reader = try AVAssetReader(asset: file.asset)
    reader.timeRange = CMTimeRange(
      start: CMTime(value: max(0, startMs), timescale: 1000), duration: CMTime(value: durationMs, timescale: 1000))
    let output = AVAssetReaderTrackOutput(track: file.track, outputSettings: [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVSampleRateKey: sampleRate,
      AVNumberOfChannelsKey: channels,
      AVLinearPCMBitDepthKey: 16,
      AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsNonInterleaved: false,
    ])
    guard reader.canAdd(output) else { throw StoryError("PCM no soportado") }
    reader.add(output)
    guard reader.startReading() else { throw reader.error ?? StoryError("no se pudo decodificar el audio") }
    var buffers: [CMSampleBuffer] = []
    while let buffer = output.copyNextSampleBuffer() {
      guard Date() < deadline else {
        reader.cancelReading()
        throw StoryError("el audio tardó demasiado")
      }
      if CMSampleBufferGetNumSamples(buffer) > 0 { buffers.append(buffer) }
    }
    guard reader.status == .completed else { throw reader.error ?? StoryError("no se pudo decodificar el audio") }
    guard let first = buffers.first, let last = buffers.last else { throw StoryError("el tramo de audio está vacío") }
    let start = CMSampleBufferGetPresentationTimeStamp(first)
    let end = CMTimeAdd(CMSampleBufferGetPresentationTimeStamp(last), CMSampleBufferGetDuration(last))
    // Pedir más allá del final devuelve a veces unas muestras sueltas: ni un fotograma.
    guard CMTimeSubtract(end, start).seconds * Double(fps) >= 1 else { throw StoryError("el tramo de audio está vacío") }
    return Clip(buffers: buffers, start: start, end: end)
  }

  // MARK: - Vídeo

  private static func write(_ clip: Clip, _ composer: StoryFrameComposer, to target: URL, deadline: Date) throws {
    let writer = try AVAssetWriter(outputURL: target, fileType: .mp4)
    writer.shouldOptimizeForNetworkUse = true
    let video = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
      kCVPixelBufferWidthKey as String: StoryFrameComposer.width,
      kCVPixelBufferHeightKey as String: StoryFrameComposer.height,
      kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
    ])
    for input in [video, audio] {
      input.expectsMediaDataInRealTime = false
      guard writer.canAdd(input) else { throw StoryError("el codificador no acepta el formato") }
      writer.add(input)
    }
    guard writer.startWriting() else { throw writer.error ?? StoryError("no arrancó el codificador") }
    // El tramo conserva los tiempos del canto: su inicio pasa a ser el cero del vídeo.
    writer.startSession(atSourceTime: clip.start)
    do {
      try feed(clip, composer, writer, video, adaptor, audio, deadline)
      // El vídeo dura lo que el audio: el último fotograma no lo alarga.
      writer.endSession(atSourceTime: clip.end)
      try finish(writer, deadline)
    } catch {
      if writer.status == .writing { writer.cancelWriting() }
      throw error
    }
  }

  /// Alimenta las dos pistas a la vez: el escritor las intercala y deja de
  /// aceptar una mientras le falte la otra.
  private static func feed(
    _ clip: Clip, _ composer: StoryFrameComposer, _ writer: AVAssetWriter, _ video: AVAssetWriterInput,
    _ adaptor: AVAssetWriterInputPixelBufferAdaptor, _ audio: AVAssetWriterInput, _ deadline: Date
  ) throws {
    let seconds = CMTimeSubtract(clip.end, clip.start).seconds
    let frames = max(1, Int((seconds * Double(fps)).rounded(.up)))
    var frame = 0
    var sample = 0
    while frame < frames || sample < clip.buffers.count {
      guard Date() < deadline else { throw StoryError("el vídeo tardó demasiado") }
      guard writer.status == .writing else { throw writer.error ?? StoryError("el codificador se detuvo") }
      var idle = true
      if sample < clip.buffers.count, audio.isReadyForMoreMediaData {
        guard audio.append(clip.buffers[sample]) else { throw writer.error ?? StoryError("falló el audio del vídeo") }
        sample += 1
        if sample == clip.buffers.count { audio.markAsFinished() }
        idle = false
      }
      if frame < frames, video.isReadyForMoreMediaData {
        let time = CMTimeAdd(clip.start, CMTime(value: Int64(frame), timescale: fps))
        try autoreleasepool {
          let pixels = try render(composer, frame, frames, adaptor)
          guard adaptor.append(pixels, withPresentationTime: time) else {
            throw writer.error ?? StoryError("falló un fotograma del vídeo")
          }
        }
        frame += 1
        if frame == frames { video.markAsFinished() }
        idle = false
      }
      if idle { usleep(2_000) }
    }
  }

  private static func render(
    _ composer: StoryFrameComposer, _ index: Int, _ total: Int, _ adaptor: AVAssetWriterInputPixelBufferAdaptor
  ) throws -> CVPixelBuffer {
    var created: CVPixelBuffer?
    if let pool = adaptor.pixelBufferPool { CVPixelBufferPoolCreatePixelBuffer(nil, pool, &created) }
    guard let buffer = created else { throw StoryError("no hay memoria para componer el vídeo") }
    CVPixelBufferLockBaseAddress(buffer, [])
    defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
    guard
      let ctx = StoryFrameComposer.context(
        data: CVPixelBufferGetBaseAddress(buffer), width: StoryFrameComposer.width, height: StoryFrameComposer.height,
        bytesPerRow: CVPixelBufferGetBytesPerRow(buffer))
    else { throw StoryError("no hay memoria para componer el vídeo") }
    composer.draw(into: ctx, index: index, total: total)
    return buffer
  }

  private static func finish(_ writer: AVAssetWriter, _ deadline: Date) throws {
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    guard done.wait(timeout: .now() + max(1, deadline.timeIntervalSinceNow)) == .success else {
      throw StoryError("el vídeo tardó demasiado")
    }
    guard writer.status == .completed else { throw writer.error ?? StoryError("no se pudo cerrar el vídeo") }
  }

  private static var videoSettings: [String: Any] {
    [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: StoryFrameComposer.width,
      AVVideoHeightKey: StoryFrameComposer.height,
      AVVideoColorPropertiesKey: [
        AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
        AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
        AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
      ],
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: videoBitrate,
        AVVideoMaxKeyFrameIntervalKey: Int(fps),
        AVVideoExpectedSourceFrameRateKey: Int(fps),
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
      ],
    ]
  }

  private static var audioSettings: [String: Any] {
    [
      AVFormatIDKey: kAudioFormatMPEG4AAC,
      AVSampleRateKey: sampleRate,
      AVNumberOfChannelsKey: channels,
      AVEncoderBitRateKey: audioBitrate,
    ]
  }
}
