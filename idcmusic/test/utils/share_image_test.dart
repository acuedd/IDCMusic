import 'package:church_of_christ/utils/share_image.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reconoce png, webp y gif por la extensión, sin importar mayúsculas', () {
    expect(imageMimeFor('/tmp/cache/abc.png'), 'image/png');
    expect(imageMimeFor('/tmp/cache/abc.WEBP'), 'image/webp');
    expect(imageMimeFor('/tmp/cache/abc.gif'), 'image/gif');
  });

  test('jpg, jpeg, sin extensión o desconocida son JPEG', () {
    expect(imageMimeFor('/tmp/cache/abc.jpg'), 'image/jpeg');
    expect(imageMimeFor('/tmp/cache/abc.jpeg'), 'image/jpeg');
    expect(imageMimeFor('/tmp/cache/abc'), 'image/jpeg');
    expect(imageMimeFor('/tmp/cache/abc.bin'), 'image/jpeg');
  });
}
