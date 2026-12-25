import 'package:church_of_christ/config/image_cache_config.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la caché de imágenes queda por debajo de los 100 MB por defecto de Flutter', () {
    final cache = ImageCache();
    configureImageCache(cache);
    expect(cache.maximumSizeBytes, lessThanOrEqualTo(48 << 20));
    expect(cache.maximumSizeBytes, greaterThanOrEqualTo(16 << 20));
    expect(cache.maximumSize, lessThanOrEqualTo(500));
  });
}
