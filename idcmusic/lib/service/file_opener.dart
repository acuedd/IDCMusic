import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Abre un archivo del teléfono con la app del sistema que lo sepa mostrar.
abstract class FileOpener {
  /// `true` si alguna app lo abrió; `false` si no hay visor para [mime].
  Future<bool> open(String path, String mime);
}

/// En Android: canal `gt.com.acuedd.idcmusic/files` (ACTION_VIEW + FileProvider).
class MethodChannelFileOpener implements FileOpener {
  static const _channel = MethodChannel('gt.com.acuedd.idcmusic/files');

  const MethodChannelFileOpener();

  @override
  Future<bool> open(String path, String mime) async {
    try {
      return await _channel.invokeMethod<bool>('open', {'path': path, 'mime': mime}) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      debugPrint('FileOpener: no se pudo abrir $path ($e)');
      return false;
    }
  }
}
