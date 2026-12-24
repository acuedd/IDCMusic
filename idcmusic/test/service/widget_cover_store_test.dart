import 'dart:io';

import 'package:church_of_christ/service/widget_cover_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('widget_cover'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('ensure descarga la portada y devuelve su ruta', () async {
    final store = WidgetCoverStore(
      client: MockClient((_) async => http.Response.bytes([1, 2, 3], 200)),
      directory: dir,
    );
    final path = await store.ensure('https://acaplayer.info/a.jpg', 'day');
    expect(path, '${dir.path}/widget/day.jpg');
    expect(File(path!).readAsBytesSync(), [1, 2, 3]);
  });

  test('la misma URL no se vuelve a pedir', () async {
    var calls = 0;
    final store = WidgetCoverStore(
      client: MockClient((_) async {
        calls++;
        return http.Response.bytes([1], 200);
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
    final failing = WidgetCoverStore(
      client: MockClient((_) async => throw const SocketException('sin red')),
      directory: dir,
    );
    expect(await failing.ensure('https://acaplayer.info/a.jpg', 'day'), isNull);
    final notFound = WidgetCoverStore(client: MockClient((_) async => http.Response('', 404)), directory: dir);
    expect(await notFound.ensure('https://acaplayer.info/a.jpg', 'day'), isNull);
    expect(await notFound.ensure(null, 'day'), isNull);
    expect(await notFound.ensure('', 'day'), isNull);
  });

  test('una portada local (file://) se usa tal cual si existe', () async {
    final local = File('${dir.path}/logo.png')..writeAsBytesSync([9]);
    final store = WidgetCoverStore(client: MockClient((_) async => fail('no debe pedir')), directory: dir);
    expect(await store.ensure(local.uri.toString(), 'now'), local.path);
  });
}
