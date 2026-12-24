import 'dart:convert';
import 'dart:typed_data';

import 'package:church_of_christ/utils/url.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  final String body;
  _FakeAdapter(this.body);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    return ResponseBody.fromString(body, 200, headers: {
      Headers.contentTypeHeader: ['text/html'],
    });
  }

  @override
  void close({bool force = false}) {}
}

List<Map<String, dynamic>> _bigList() => [
      for (var i = 0; i < 3000; i++)
        {'id_resource': i, 'title_resource': 'Canto número $i', 'path': 'audio/$i.mp3', 'tags': <dynamic>[]},
    ];

void main() {
  group('Connection.decodeResponse', () {
    test('String con JSON válido → Map decodificado', () async {
      final data = await Connection.decodeResponse('{"valido":1,"version":"4.0.3"}');
      expect(data, isA<Map>());
      expect(data['version'], '4.0.3');
    });

    test('String que no es JSON → se devuelve el String tal cual', () async {
      const html = '<html>One moment, please...</html>';
      expect(await Connection.decodeResponse(html), html);
    });

    test('respuesta ya decodificada (Map) → se devuelve igual', () async {
      final map = {'valido': 1};
      expect(await Connection.decodeResponse(map), same(map));
    });

    test('JSON grande (por encima del umbral) se decodifica completo', () async {
      final body = jsonEncode({'valido': 1, 'resources': _bigList()});
      expect(body.length, greaterThan(Connection.inlineDecodeLimit));
      final data = await Connection.decodeResponse(body);
      final resources = data['resources'] as List;
      expect(resources, hasLength(3000));
      expect(resources.last['title_resource'], 'Canto número 2999');
    });

    test('JSON grande que no es válido → se devuelve el String', () async {
      final body = '${jsonEncode(_bigList())}<!-- cortado';
      expect(body.length, greaterThan(Connection.inlineDecodeLimit));
      expect(await Connection.decodeResponse(body), body);
    });
  });

  test('connect decodifica una respuesta grande servida como text/html', () async {
    final body = jsonEncode({'valido': 1, 'resources': _bigList()});
    final conn = Connection(dio: Dio()..httpClientAdapter = _FakeAdapter(body));
    final data = await conn.connect('songs', {});
    expect(data, isA<Map>());
    expect((data['resources'] as List), hasLength(3000));
  });
}
