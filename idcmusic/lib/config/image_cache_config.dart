import 'package:flutter/painting.dart';

/// Tope de la caché de imágenes decodificadas. Flutter reserva 100 MB y 1000
/// imágenes por defecto; en un teléfono de 2 GB eso compite con el audio y el
/// catálogo y acaba en cierres por memoria. Las miniaturas ya se decodifican
/// a su tamaño (CoverArt), así que 40 MB cubren varias pantallas de listas.
void configureImageCache([ImageCache? cache]) {
  final c = cache ?? PaintingBinding.instance.imageCache;
  c.maximumSizeBytes = 40 << 20;
  c.maximumSize = 400;
}
