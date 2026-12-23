// Genera assets/icons/splash_android12.png: el logo centrado con margen para
// que el círculo del splash de Android 12 no lo recorte.
import 'dart:io';
import 'package:image/image.dart' as img;

void main() {
  final src = img.decodePng(File('assets/icons/acamusic.png').readAsBytesSync())!;
  final side = (src.width * 1.75).round();
  final canvas = img.Image(width: side, height: side, numChannels: 4);
  img.compositeImage(canvas, src, dstX: (side - src.width) ~/ 2, dstY: (side - src.height) ~/ 2);
  File('assets/icons/splash_android12.png').writeAsBytesSync(img.encodePng(canvas));
  print('ok ${canvas.width}x${canvas.height}');
}
