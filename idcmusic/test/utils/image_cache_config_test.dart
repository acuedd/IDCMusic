import 'package:church_of_christ/config/image_cache_config.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la caché de imágenes queda por debajo de los 100 MB por defecto de Flutter', () {
    final cache = ImageCache();
    configureImageCache(PerformanceProfile.forTier(PerformanceTier.high), cache);
    expect(cache.maximumSizeBytes, lessThanOrEqualTo(48 << 20));
    expect(cache.maximumSizeBytes, greaterThanOrEqualTo(16 << 20));
    expect(cache.maximumSize, lessThanOrEqualTo(500));
  });

  test('TC-014: los topes salen del perfil', () {
    final cache = ImageCache();
    configureImageCache(PerformanceProfile.forTier(PerformanceTier.low), cache);
    expect((cache.maximumSizeBytes, cache.maximumSize), (20 << 20, 200));
    configureImageCache(PerformanceProfile.forTier(PerformanceTier.high), cache);
    expect((cache.maximumSizeBytes, cache.maximumSize), (40 << 20, 400));
  });
}
