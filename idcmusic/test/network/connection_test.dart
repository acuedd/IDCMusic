import 'dart:convert';
import 'dart:typed_data';

import 'package:church_of_christ/utils/url.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';

/// Adaptador HTTP falso: captura la petición y responde lo que se le indique.
class FakeAdapter implements HttpClientAdapter {
  RequestOptions? captured;
  final String body;
  final int status;
  final String contentType;
  FakeAdapter(this.body, {this.status = 200, this.contentType = 'application/json'});

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    captured = options;
    return ResponseBody.fromString(body, status, headers: {
      Headers.contentTypeHeader: [contentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  Connection withAdapter(FakeAdapter adapter) => Connection(dio: Dio()..httpClientAdapter = adapter);

  test('envía o/f/m y los filtros como query string a webservice.php', () async {
    final adapter = FakeAdapter(jsonEncode({"valido": 1, "resources": []}));
    final data = await withAdapter(adapter).connect("songs", {"idCollection": "9"});
    final uri = adapter.captured!.uri;
    expect(uri.path, endsWith('/webservice.php'));
    expect(uri.toString(), startsWith(Url.getURL()));
    expect(adapter.captured!.method, 'POST');
    expect(uri.queryParameters['o'], Connection.myOperations['songs']);
    expect(uri.queryParameters['f'], 'json');
    expect(uri.queryParameters['m'], 'am');
    expect(uri.queryParameters['idCollection'], '9');
    expect(data['valido'], 1);
  });

  test('JSON servido como text/html se decodifica igual', () async {
    final adapter = FakeAdapter(jsonEncode({"valido": 1, "version": "3.6.0"}), contentType: 'text/html');
    final data = await withAdapter(adapter).connect("versionApp", {});
    expect(data, isA<Map>());
    expect(data['version'], '3.6.0');
  });

  test('HTML (desafío anti-bot) se devuelve como texto, no revienta', () async {
    final adapter = FakeAdapter('<html>One moment, please...</html>', contentType: 'text/html');
    final data = await withAdapter(adapter).connect("songs", {});
    expect(data, isA<String>());
  });

  test('HTTP != 200 lanza DioException con el status', () async {
    final adapter = FakeAdapter('nope', status: 500, contentType: 'text/plain');
    expect(
      () => withAdapter(adapter).connect("songs", {}),
      throwsA(isA<DioException>().having((e) => e.response?.statusCode, 'status', 500)),
    );
  });

  group('logs de tráfico', () {
    late List<String> lines;

    setUp(() {
      lines = [];
      final previousPrint = debugPrint;
      final previousVerbose = Connection.verboseLogs;
      debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
      addTearDown(() {
        debugPrint = previousPrint;
        Connection.verboseLogs = previousVerbose;
      });
    });

    test('TC-005: sin verboseLogs no se registra nada', () async {
      Connection.verboseLogs = false;
      final connection = withAdapter(FakeAdapter(jsonEncode({"valido": 1})));
      await connection.connect('songs', {"idCollection": "9"});
      await connection.fetchData('https://x/letra.txt');
      expect(lines, isEmpty);
    });

    test('TC-006: con verboseLogs se registra la URL', () async {
      Connection.verboseLogs = true;
      await withAdapter(FakeAdapter(jsonEncode({"valido": 1}))).connect('songs', {"idCollection": "9"});
      expect(lines, contains(contains('webservice.php')));
    });
  });

  test('sin servidor la petición falla en menos de 10 s en vez de 45 s', () {
    expect(Connection.connectTimeout, lessThanOrEqualTo(const Duration(seconds: 10)));
    expect(Connection.receiveTimeout, lessThanOrEqualTo(const Duration(seconds: 30)));
  });

}
