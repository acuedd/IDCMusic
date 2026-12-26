import Flutter
import Foundation

/// Canal `story` en iOS: mismo contrato y mismos códigos de error que
/// `MainActivity.kt`. El trabajo corre en una cola global y la respuesta vuelve
/// al hilo principal.
enum StoryChannel {
  private static let name = "gt.com.acuedd.idcmusic/story"

  static func register(with messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: name, binaryMessenger: messenger).setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "waveform": waveform(args, result)
      case "encode": encode(args, result)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func waveform(_ args: [String: Any], _ result: @escaping FlutterResult) {
    guard let path = args["path"] as? String else {
      result(FlutterError(code: "waveform", message: "falta la ruta", details: nil))
      return
    }
    let buckets = args["buckets"] as? Int ?? 240
    run(errorCode: "waveform", result) { try AudioWaveform.compute(path: path, buckets: buckets) }
  }

  private static func encode(_ args: [String: Any], _ result: @escaping FlutterResult) {
    guard let png = args["png"] as? String, let audio = args["audio"] as? String, let out = args["out"] as? String
    else {
      result(FlutterError(code: "encode_failed", message: "faltan argumentos", details: nil))
      return
    }
    let startMs = args["startMs"] as? Int64 ?? 0
    let durationMs = args["durationMs"] as? Int64 ?? 0
    // Claves de la animación: opcionales; sin ellas el vídeo es la tarjeta fija.
    let animation = StoryAnimation(
      cover: args["cover"] as? String,
      coverRect: args["coverRect"] as? [Int],
      coverRadius: args["coverRadius"] as? Int ?? 0,
      mascot: args["mascot"] as? String ?? "none",
      mascotRect: args["mascotRect"] as? [Int],
      coverMotion: args["coverMotion"] as? String ?? "zoom",
      mascotFrames: args["mascotFrames"] as? [String] ?? [])
    run(errorCode: "encode_failed", result) {
      try StoryVideoEncoder.encode(
        png: png, audio: audio, startMs: startMs, durationMs: durationMs, out: out, animation: animation)
    }
  }

  private static func run(errorCode: String, _ result: @escaping FlutterResult, _ work: @escaping () throws -> Any) {
    DispatchQueue.global(qos: .userInitiated).async {
      let answer: Any
      do {
        answer = try work()
      } catch {
        answer = FlutterError(code: errorCode, message: error.localizedDescription, details: nil)
      }
      DispatchQueue.main.async { result(answer) }
    }
  }
}
