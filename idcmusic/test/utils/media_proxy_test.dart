import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/media_proxy.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final proxy = Uri.parse('https://acaplayer.info/app/media.php');
  const id = '1zXMZYIj0McZ-yRBqAAVYPMjB3qbKY26S';

  group('driveFileId', () {
    test('saca el identificador de las formas de enlace de Drive', () {
      expect(driveFileId('https://drive.google.com/uc?export=view&id=$id'), id);
      expect(driveFileId('https://drive.usercontent.google.com/download?id=$id&export=view&authuser=1'), id);
      expect(driveFileId('https://drive.google.com/file/d/$id/view?usp=sharing'), id);
      expect(driveFileId('https://docs.google.com/uc?id=$id'), id);
    });

    test('no confunde otros servidores ni identificadores raros', () {
      expect(driveFileId('https://acaplayer.info/var/resource/Musica/a.m4a'), isNull);
      expect(driveFileId('https://otro.example/uc?id=$id'), isNull);
      expect(driveFileId('https://drive.google.com/uc?id=../../etc'), isNull);
      expect(driveFileId('https://drive.google.com/uc?export=view'), isNull);
      expect(driveFileId(''), isNull);
    });
  });

  group('proxiedAudioUrl', () {
    test('un audio de Drive pasa por media.php del mismo origen', () {
      expect(
        proxiedAudioUrl('https://drive.google.com/uc?export=view&id=$id', proxy),
        'https://acaplayer.info/app/media.php?id=$id',
      );
    });

    test('lo que no es de Drive queda igual', () {
      const propia = 'https://acaplayer.info/var/resource/Musica/a.m4a';
      expect(proxiedAudioUrl(propia, proxy), propia);
      expect(proxiedAudioUrl('file:///data/a.mp3', proxy), 'file:///data/a.mp3');
    });
  });

  group('Url.playable', () {
    tearDown(() => AppPlatform.debugIsWeb = null);

    test('en el navegador desvía Drive al proxy', () {
      AppPlatform.debugIsWeb = true;
      expect(Url.playable('https://drive.google.com/uc?export=view&id=$id'), '${Url.mediaProxy}?id=$id');
      expect(Url.mediaProxy.path, endsWith('/media.php'));
    });

    test('en el teléfono no toca la URL', () {
      AppPlatform.debugIsWeb = false;
      const drive = 'https://drive.google.com/uc?export=view&id=$id';
      expect(Url.playable(drive), drive);
    });
  });
}
