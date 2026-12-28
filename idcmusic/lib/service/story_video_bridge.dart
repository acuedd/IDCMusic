import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Codificador nativo del estado con audio: une la tarjeta PNG y un tramo del
/// canto en un MP4 vertical.
abstract class StoryVideoBridge {
  /// Si la plataforma tiene codificador (Android e iOS).
  bool get isSupported;

  /// Escribe el MP4 en [out] y devuelve su ruta. Los errores del nativo se
  /// propagan (`PlatformException`, `MissingPluginException`).
  ///
  /// Animación (opcional): [cover] es la portada aparte que se acerca dentro
  /// de [coverRect] (`[x, y, w, h]` en px de tarjeta) con [coverRadius];
  /// [mascot] (`voice`, `emblem`, `choir` o `none`) canta en [mascotRect].
  /// [coverMotion]: `zoom` (se acerca), `spin` (gira como un disco) o `none`
  /// (fija). [mascotFrames] son los PNG de la mascota ya pintados por Dart, en
  /// orden: los usa iOS; Android tiene sus propios dibujos y los ignora.
  Future<String> encode({
    required String png,
    required String audio,
    required int startMs,
    required int durationMs,
    required String out,
    String? cover,
    List<int>? coverRect,
    int coverRadius = 0,
    String mascot = 'none',
    List<int>? mascotRect,
    String coverMotion = 'zoom',
    List<String>? mascotFrames,
  });

  /// Forma de onda del audio en [path]: [buckets] valores RMS normalizados
  /// a 0..1 sobre toda la duración; `null` si no se puede calcular.
  Future<List<double>?> waveform(String path, int buckets);
}

/// Puente real (canal `gt.com.acuedd.idcmusic/story`, `StoryVideoEncoder.kt` y
/// `StoryVideoEncoder.swift`).
class MethodChannelStoryVideoBridge implements StoryVideoBridge {
  static const _channel = MethodChannel('gt.com.acuedd.idcmusic/story');

  const MethodChannelStoryVideoBridge();

  @override
  bool get isSupported =>
      !AppPlatform.isWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<String> encode({
    required String png,
    required String audio,
    required int startMs,
    required int durationMs,
    required String out,
    String? cover,
    List<int>? coverRect,
    int coverRadius = 0,
    String mascot = 'none',
    List<int>? mascotRect,
    String coverMotion = 'zoom',
    List<String>? mascotFrames,
  }) async {
    final path = await _channel.invokeMethod<String>('encode', {
      'png': png,
      'audio': audio,
      'startMs': startMs,
      'durationMs': durationMs,
      'out': out,
      'cover': cover,
      'coverRect': coverRect,
      'coverRadius': coverRadius,
      'mascot': mascot,
      'mascotRect': mascotRect,
      'coverMotion': coverMotion,
      'mascotFrames': mascotFrames,
    });
    if (path == null) throw PlatformException(code: 'encode_failed', message: 'el codificador no devolvió ruta');
    return path;
  }

  @override
  Future<List<double>?> waveform(String path, int buckets) async {
    try {
      final values = await _channel.invokeListMethod<num>('waveform', {'path': path, 'buckets': buckets});
      return values?.map((v) => v.toDouble()).toList();
    } on PlatformException catch (_) {
      return null;
    } on MissingPluginException catch (_) {
      return null;
    }
  }
}
