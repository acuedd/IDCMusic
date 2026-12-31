import 'dart:convert';
import 'dart:io';

import 'package:church_of_christ/config/net/app_http.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/media_proxy.dart';
import 'package:church_of_christ/utils/off_main.dart';

class Url {
  static const debug = "https://acaplayer.info";
  static const release = "https://acaplayer.info";

  /// Permite apuntar a otro servidor sin tocar código, p. ej. el mock local:
  /// `--dart-define=API_BASE=http://10.0.2.2:8787`.
  static const String _override = String.fromEnvironment('API_BASE', defaultValue: '');
  
  
  // About page
  static const String authorStore = 'https://play.google.com/store/apps/developer?id=acuedd';
  static const String authorAppStore = "https://apps.apple.com/gt/developer/edward-guillermo-lopez/id1482988460";
  static const String playStore = 'https://play.google.com/store/apps/details?id=gt.com.acuedd.idcmusic';
  /// EnUnisono, el himnario del mismo autor.
  static const String enUnisono = 'https://play.google.com/store/apps/details?id=gt.com.acuedd.enunisono';
  static const String appStore = "https://apps.apple.com/gt/app/acapella-music-idc/id1564129767";
  static const String appStoreID = "1564129767";
  static const String apiTelegramChannel = "https://t.me/AcapellaMusicApp";
  static const String apiTelegramGroup = "https://t.me/+0ym98NT24I1mM2Fh";
  static const String apiInstagram = "https://instagram.com/acuedd";

  static const Map<String, String> authorEmail = {
    'subject': "Acapella music app",
    "address": "acuedd@gmail.com",
  };
  static const String appName = "Acaplayer";

  static var isDebug = false;

  /// URL absoluta de un recurso del servidor (imagen, audio). Vacío si no hay.
  static String media(dynamic path) {
    final p = path?.toString() ?? '';
    if (p.isEmpty || p == 'null') return '';
    if (p.startsWith('http://') || p.startsWith('https://')) return p;
    return '${getURL()}/$p';
  }

  static String getURL() {
    final isWeb = AppPlatform.isWeb;
    return resolveBase(isWeb: isWeb, origin: isWeb ? pageOrigin : '', override: _override);
  }

  /// Servidor que sirve la página web. `Uri.origin` lanza si la página no viene de un servidor (tests, `file:`).
  static String get pageOrigin {
    final page = Uri.base;
    return page.isScheme('https') || page.isScheme('http') ? page.origin : release;
  }

  /// `media.php`, junto a la app web: trae los audios de Drive desde el servidor.
  static Uri get mediaProxy {
    final page = Uri.base;
    return page.isScheme('https') || page.isScheme('http')
        ? page.resolve('media.php')
        : Uri.parse('$release/app/media.php');
  }

  /// La URL de audio que se puede pedir de verdad: en el navegador, los audios
  /// de Drive pasan por [mediaProxy]; en el teléfono no cambia nada.
  static String playable(String url) => AppPlatform.isWeb ? proxiedAudioUrl(url, mediaProxy) : url;

  /// Servidor de la API y de los archivos. En web es el mismo [origin] que
  /// sirve la página, porque el servidor no envía cabeceras CORS (y así vale
  /// con y sin `www`).
  @visibleForTesting
  static String resolveBase({required bool isWeb, required String origin, required String override}) {
    if (override.isNotEmpty) return override;
    if (isWeb) return origin;
    return Url.isDebug ? Url.debug : Url.release;
  }


  static const String strAcknoledgementChurch =
      'A la iglesia de Cristo en Mixco Nueva Jerusalén, Guatemala, por su amor y cariño.\n\n'
      'Romanos 16:16\n'
      'Saludaos los unos a los otros con ósculo santo. Os saludan todas las iglesias de Cristo.\n\n'
      'A ti, por descargar la app y compartirla con otros, esperando que sea de bendición '
      'a cualquier persona que la descargue y escuche alabanzas al Creador.';

  static const String strAcknoledgement =
      'A Dios, por su ayuda, providencia y por todas sus bendiciones.\n\n'
      'Al Hno. Guillermo Acu y a Nancy de Acu, por sus ánimos y confianza '
      'para la realización de este proyecto.\n\n'
      'A las personas que apoyan esta iniciativa.\n\n'
      'Romanos 11:36\n'
      'Porque de él, y por él, y para él, son todas las cosas. A él sea la gloria por los siglos. Amén.';

  static const String thanksToArtist =
      'Agradecemos a todos los artistas que de buena voluntad han permitido compartir '
      'sus discografías de forma gratuita. Si deseas que todo el material futuro siga '
      'siendo libre y gratuito, apoya a tu artista más cercano.\n\n'
      'Si eres artista y te gustaría compartir tu talento, escríbeme por el grupo de '
      'Telegram o por Instagram, en la sección «Autor».';

  static const String patreon = "Publicar para iOS y mantener los servidores tienen un costo, si deseas colaborar para que todo siga siendo completamente gratis, pínchale en \"Contáctame.\""+
                                "\n\n" +
                                "Si quieres formar parte del equipo y apoyar con tiempo, mantenimiento o nuevas ideas también pínchale a \"Contáctame\"";

  static const String disclaimer =
      "Acaplayer es gratuita, sin anuncios y sin fines de lucro. Los cantos a capela, las portadas y las letras del catálogo "
      "son grabaciones de los coros de la Iglesia de Cristo, publicadas por la propia Iglesia en acaplayer.info para que cualquiera "
      "pueda escucharlas y descargarlas para uso personal. Los derechos de cada canto pertenecen a sus autores e intérpretes; "
      "esta app no se adueña de ninguno.\n\n"
      "Si crees que algún contenido no debería estar aquí o no cuenta con los permisos necesarios, escríbenos desde "
      "«Platiquemos de la app» y lo retiraremos mientras lo revisamos.";
}

class Connection {
  static const Map<String, String> myOperations = {
    "songs": "b6009cea-0500-11eb-b265-0242ac130002",
    "collections": "f0dd5ef2-04f5-11eb-b265-0242ac130002",
    "authors": "2bcaa998-04f1-11eb-b265-0242ac130002",
    "versionApp": "d9236557-3f5e-11ec-8c0c-0242ac120003",
    "checkUpDateFavoriteList": "583cb499-53d0-11ec-980c-0242ac190003",
    "getAnnotations": "0675d959-57c6-11ec-a43c-0242ac190002",
  };

  /// Tiempos de espera del cliente compartido (ver [AppHttp]).
  static const Duration connectTimeout = AppHttp.connectTimeout;
  static const Duration receiveTimeout = AppHttp.receiveTimeout;

  /// Registra URL, parámetros y respuesta de cada petición. En release queda
  /// apagado y ni siquiera se convierte la respuesta a texto.
  static bool verboseLogs = kDebugMode;

  /// Cliente inyectable (en tests, un Dio con adaptador falso).
  final Dio? _client;
  Connection({Dio? dio}) : _client = dio;

  /// El cliente en uso: el inyectado o el compartido de la app.
  @visibleForTesting
  Dio get client => _dio();

  Dio _dio() => _client ?? AppHttp.dio;

  /// Llama a una operación de `webservice.php`. Devuelve el JSON decodificado
  /// (normalmente un `Map` con `valido` y `razon`).
  Future<dynamic> connect(String operation, Map<dynamic, dynamic> params,
      {bool boolIsJson = false}) async {
    final allParams = <String, dynamic>{
      "o": myOperations[operation],
      "f": "json",
      "m": "am",
      ...params.map((k, v) => MapEntry(k.toString(), v)),
    };

    if (verboseLogs) {
      debugPrint("URL --> ${Url.getURL()}/webservice.php");
      debugPrint('---api-params----->$allParams');
    }
    final Response<dynamic> response;
    if (boolIsJson) {
      response = await _dio().post('${Url.getURL()}/webservice.php',
          options: Options(headers: {HttpHeaders.contentTypeHeader: "application/json"}),
          data: jsonEncode(params));
    } else {
      response = await _dio().post('${Url.getURL()}/webservice.php', queryParameters: allParams);
    }
    if (verboseLogs) debugPrint('---api-response----->$response');
    return await decodeResponse(response.data);
  }

  /// Descarga un recurso (texto) de una URL cualquiera.
  Future<dynamic> fetchData(String url, {Map<String, dynamic>? parameters}) async {
    if (verboseLogs) debugPrint("URL --> $url");
    final response = await _dio().get(url, queryParameters: parameters);
    return response.data;
  }

  /// Por debajo de este tamaño (en caracteres) el JSON se decodifica en el
  /// mismo hilo: arrancar un isolate cuesta más que decodificar unos pocos KB.
  /// Por encima (p. ej. la lista de canciones, hasta 2000 elementos) se hace
  /// fuera del hilo de la interfaz para no provocar pausas de GC en un frame.
  static const int inlineDecodeLimit = 16 * 1024;

  /// El servidor a veces responde JSON con `Content-Type: text/html`, en cuyo
  /// caso Dio entrega un String; aquí se decodifica de todos modos. Si no es
  /// JSON válido se devuelve el String tal cual; si no es String, sin cambios.
  @visibleForTesting
  static Future<dynamic> decodeResponse(dynamic data) async {
    if (data is! String) return data;
    if (data.length < inlineDecodeLimit) return _tryDecode(data);
    return offMain(() => _tryDecode(data));
  }

  static dynamic _tryDecode(String data) {
    try {
      return jsonDecode(data);
    } catch (_) {
      return data;
    }
  }
}
