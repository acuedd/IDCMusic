import 'dart:io';

import 'package:church_of_christ/utils/app_share.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  const window = Rect.fromLTWH(0, 0, 1180, 820);

  setUp(() {
    AppShare.isApple = () => true;
    AppShare.fallbackOrigin = () => Rect.fromCenter(center: window.center, width: 1, height: 1);
  });
  tearDown(AppShare.reset);

  group('AppShare.withOrigin', () {
    test('en iPad añade un origen dentro de la ventana cuando falta', () {
      final p = AppShare.withOrigin(ShareParams(subject: 'Acaplayer', text: 'hola'));
      expect(p.sharePositionOrigin, isNotNull);
      expect(window.contains(p.sharePositionOrigin!.center), isTrue);
      expect(p.text, 'hola');
      expect(p.subject, 'Acaplayer');
    });

    test('respeta el origen que ya traía la llamada', () {
      const mio = Rect.fromLTWH(10, 20, 30, 40);
      final p = AppShare.withOrigin(ShareParams(text: 'x', sharePositionOrigin: mio));
      expect(p.sharePositionOrigin, mio);
    });

    test('conserva los archivos y el resto de campos', () {
      final files = [XFile('/tmp/a.png', mimeType: 'image/png')];
      final p = AppShare.withOrigin(ShareParams(text: 'x', files: files, fileNameOverrides: const ['a.png']));
      expect(p.files, same(files));
      expect(p.fileNameOverrides, const ['a.png']);
    });

    test('en Android no toca los parámetros', () {
      AppShare.isApple = () => false;
      final original = ShareParams(text: 'x');
      final p = AppShare.withOrigin(original);
      expect(p, same(original));
      expect(p.sharePositionOrigin, isNull);
    });
  });

  test('AppShare.share envía los parámetros con origen al remitente', () async {
    ShareParams? enviado;
    AppShare.sender = (p) async {
      enviado = p;
      return const ShareResult('ok', ShareResultStatus.success);
    };
    await AppShare.share(ShareParams(text: 'x'));
    expect(enviado?.sharePositionOrigin, isNotNull);
  });

  test('ninguna llamada a compartir salta la puerta común', () {
    final directas = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('app_share.dart'))
        .where((f) => f.readAsStringSync().contains('SharePlus.instance.share('))
        .map((f) => f.path)
        .toList();
    expect(directas, isEmpty, reason: 'usa AppShare.share para que iPad reciba su origen');
  });
}
