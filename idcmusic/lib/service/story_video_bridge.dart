import 'dart:io';

import 'package:flutter/services.dart';

/// Codificador nativo del estado con audio: une la tarjeta PNG y un tramo del
/// canto en un MP4 vertical.
abstract class StoryVideoBridge {
  /// Si la plataforma tiene codificador (solo Android).
  bool get isSupported;

  /// Escribe el MP4 en [out] y devuelve su ruta. Los errores del nativo se
  /// propagan (`PlatformException`, `MissingPluginException`).
  Future<String> encode({
    required String png,
    required String audio,
    required int startMs,
    required int durationMs,
    required String out,
  });
}

/// Puente real (canal `gt.com.acuedd.idcmusic/story`, `StoryVideoEncoder.kt`).
class MethodChannelStoryVideoBridge implements StoryVideoBridge {
  static const _channel = MethodChannel('gt.com.acuedd.idcmusic/story');

  const MethodChannelStoryVideoBridge();

  @override
  bool get isSupported => Platform.isAndroid;

  @override
  Future<String> encode({
    required String png,
    required String audio,
    required int startMs,
    required int durationMs,
    required String out,
  }) async {
    final path = await _channel.invokeMethod<String>('encode', {
      'png': png,
      'audio': audio,
      'startMs': startMs,
      'durationMs': durationMs,
      'out': out,
    });
    if (path == null) throw PlatformException(code: 'encode_failed', message: 'el codificador no devolvió ruta');
    return path;
  }
}
