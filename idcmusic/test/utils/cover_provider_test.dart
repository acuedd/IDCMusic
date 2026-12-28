import 'package:cached_network_image/cached_network_image.dart';
import 'package:cached_network_image_platform_interface/cached_network_image_platform_interface.dart'
    show ImageRenderMethodForWeb;
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const url = 'https://acaplayer.info/var/collection/image/portada.png';

  test('la portada remota se descarga y se identifica por su contenido en web', () {
    // El servidor entrega JPEG con tipo image/png: el motor web, que se fía de
    // la cabecera, no los decodifica si se le da la URL directamente.
    expect(Utils.coverProvider(url).imageRenderMethodForWeb, ImageRenderMethodForWeb.HttpGet);
  });

  test('Utils.image usa ese mismo proveedor, con y sin redimensionado', () {
    final plain = Utils.image(url) as Image;
    expect((plain.image as CachedNetworkImageProvider).imageRenderMethodForWeb, ImageRenderMethodForWeb.HttpGet);

    final resized = Utils.image(url, cacheWidth: 200) as Image;
    final inner = (resized.image as ResizeImage).imageProvider as CachedNetworkImageProvider;
    expect(inner.imageRenderMethodForWeb, ImageRenderMethodForWeb.HttpGet);

    final provider = Utils.image(url, justprovide: true) as CachedNetworkImageProvider;
    expect(provider.imageRenderMethodForWeb, ImageRenderMethodForWeb.HttpGet);
  });
}
