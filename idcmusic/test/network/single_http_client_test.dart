import 'dart:io';

import 'package:church_of_christ/config/net/app_http.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter_test/flutter_test.dart';

/// La app habla HTTP con un solo cliente (Dio) compartido: una configuración
/// de tiempos y cabeceras, conexiones reutilizadas y una sola dependencia.
void main() {
  tearDown(AppHttp.reset);

  test('Connection sin cliente inyectado reutiliza el Dio compartido de la app', () {
    final a = Connection().client;
    final b = Connection().client;
    expect(identical(a, b), isTrue, reason: 'antes se creaba un Dio por petición');
    expect(identical(a, AppHttp.dio), isTrue);
    expect(a.options.connectTimeout, Connection.connectTimeout);
    expect(a.options.receiveTimeout, Connection.receiveTimeout);
    expect(a.options.headers['X-Requested-With'], 'XMLHttpRequest');
  });

  test('ni pubspec ni lib/ dependen del paquete http', () {
    final pubspec = File('pubspec.yaml').readAsLinesSync();
    expect(pubspec.where((l) => RegExp(r'^\s+http:').hasMatch(l)), isEmpty);
    final importers = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && f.readAsStringSync().contains("package:http/"))
        .map((f) => f.path)
        .toList();
    expect(importers, isEmpty);
  });
}
