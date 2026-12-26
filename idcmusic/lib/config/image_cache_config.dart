import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:flutter/painting.dart';

/// Tope de la caché de imágenes decodificadas. Flutter reserva 100 MB y 1000
/// imágenes por defecto; en un teléfono de 2 GB eso compite con el audio y el
/// catálogo y acaba en cierres por memoria. Las miniaturas ya se decodifican
/// a su tamaño (CoverArt), así que 40 MB cubren varias pantallas de listas; los
/// teléfonos más modestos bajan de ahí según su [profile].
void configureImageCache(PerformanceProfile profile, [ImageCache? cache]) {
  final c = cache ?? PaintingBinding.instance.imageCache;
  c.maximumSizeBytes = profile.imageCacheBytes;
  c.maximumSize = profile.imageCacheEntries;
}
