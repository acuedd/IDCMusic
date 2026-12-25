import 'package:cached_network_image/cached_network_image.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('TC-007: CoverArt decodifica al tamaño físico que muestra', (tester) async {
    await tester.pumpWidget(const MediaQuery(
      data: MediaQueryData(devicePixelRatio: 2),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: CoverArt(imageUrl: 'https://x/a.png', label: 'Himnos', size: 48)),
      ),
    ));
    final provider = tester.widget<Image>(find.byType(Image)).image;
    expect(provider, isA<ResizeImage>());
    final resized = provider as ResizeImage;
    expect(resized.width, 96);
    expect(resized.height, 96);
    expect(resized.policy, ResizeImagePolicy.fit, reason: 'una foto no cuadrada no debe deformarse');
    expect(resized.imageProvider, isA<CachedNetworkImageProvider>());
  });

  test('TC-008: Utils.image sin cacheWidth no redimensiona', () {
    final image = Utils.image('https://x/a.png', width: 300.0, height: 300.0) as Image;
    expect(image.image, isA<CachedNetworkImageProvider>());
  });

  testWidgets('Utils.coverCachePx convierte un ancho lógico a píxeles físicos con tope', (tester) async {
    late int px, capped;
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(devicePixelRatio: 3, size: Size(400, 800)),
      child: Builder(builder: (context) {
        px = Utils.coverCachePx(context, 200);
        capped = Utils.coverCachePx(context, 2000);
        return const SizedBox();
      }),
    ));
    expect(px, 600);
    expect(capped, 1440, reason: 'nunca más de 1440 px: una portada mayor no se ve y sí pesa en memoria');
  });

}
