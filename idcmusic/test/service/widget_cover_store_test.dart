import 'dart:io';
import 'dart:typed_data';

import 'package:church_of_christ/service/widget_cover_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// Adaptador HTTP falso: responde lo que diga [handler] o lanza lo que lance.
class _FakeAdapter implements HttpClientAdapter {
  final Future<ResponseBody> Function(RequestOptions options) handler;
  _FakeAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

Dio _dioWith(Future<ResponseBody> Function(RequestOptions) handler) => Dio()..httpClientAdapter = _FakeAdapter(handler);

ResponseBody _bytes(List<int> data, [int status = 200]) =>
    ResponseBody.fromBytes(Uint8List.fromList(data), status, headers: {
      Headers.contentTypeHeader: ['image/jpeg'],
    });

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('widget_cover'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('ensure descarga la portada y devuelve su ruta', () async {
    final store = WidgetCoverStore(dio: _dioWith((_) async => _bytes([1, 2, 3])), directory: dir);
    final path = await store.ensure('https://acaplayer.info/a.jpg', 'day');
    expect(path, '${dir.path}/widget/day.jpg');
    expect(File(path!).readAsBytesSync(), [1, 2, 3]);
  });

  test('la misma URL no se vuelve a pedir', () async {
    var calls = 0;
    final store = WidgetCoverStore(
      dio: _dioWith((_) async {
        calls++;
        return _bytes([1]);
      }),
      directory: dir,
    );
    await store.ensure('https://acaplayer.info/a.jpg', 'now');
    final again = await store.ensure('https://acaplayer.info/a.jpg', 'now');
    expect(calls, 1);
    expect(again, '${dir.path}/widget/now.jpg');
    await store.ensure('https://acaplayer.info/b.jpg', 'now');
    expect(calls, 2);
  });

  test('un fallo de red, un estado distinto de 200 o una URL nula devuelven null', () async {
    final failing = WidgetCoverStore(dio: _dioWith((_) async => throw const SocketException('sin red')), directory: dir);
    expect(await failing.ensure('https://acaplayer.info/a.jpg', 'day'), isNull);
    final notFound = WidgetCoverStore(dio: _dioWith((_) async => _bytes([], 404)), directory: dir);
    expect(await notFound.ensure('https://acaplayer.info/a.jpg', 'day'), isNull);
    expect(await notFound.ensure(null, 'day'), isNull);
    expect(await notFound.ensure('', 'day'), isNull);
  });

  test('una portada local (file://) se usa tal cual si existe', () async {
    final local = File('${dir.path}/logo.png')..writeAsBytesSync([9]);
    final store = WidgetCoverStore(dio: _dioWith((_) async => fail('no debe pedir')), directory: dir);
    expect(await store.ensure(local.uri.toString(), 'now'), local.path);
  });
}
