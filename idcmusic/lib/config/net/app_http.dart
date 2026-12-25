import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Único cliente HTTP de la app. Lo comparten la API (`Connection`), la
/// descarga de canciones y la portada del widget: una sola configuración de
/// tiempos y cabeceras, y las conexiones se reutilizan entre peticiones en
/// vez de abrir un cliente nuevo por llamada.
class AppHttp {
  AppHttp._();

  /// Conectar: 10 s bastan para saber que no hay servidor; con 45 s Inicio
  /// quedaba en esqueletos casi un minuto sin red. Recibir: entre trozos de
  /// respuesta, holgado para el catálogo completo en redes lentas.
  static const Duration connectTimeout = Duration(seconds: 10);
  static const Duration receiveTimeout = Duration(seconds: 30);

  static Dio? _dio;

  static Dio get dio => _dio ??= Dio(BaseOptions(
        connectTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
        headers: const {"X-Requested-With": "XMLHttpRequest"},
      ));

  /// Olvida la instancia compartida (tests).
  @visibleForTesting
  static void reset() => _dio = null;
}
