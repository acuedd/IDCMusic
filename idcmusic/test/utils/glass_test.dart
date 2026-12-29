import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('base-vidrio TC-006: la calidad del vidrio sale del nivel de rendimiento', () {
    expect(glassQualityFor(PerformanceTier.high), GlassQuality.full);
    expect(glassQualityFor(PerformanceTier.medium), GlassQuality.reduced);
    expect(glassQualityFor(PerformanceTier.low), GlassQuality.flat);
  });

  test('base-vidrio TC-007: qué capas desenfocan en cada calidad', () {
    for (final dark in [true, false]) {
      double sigma(GlassLayer layer, GlassQuality quality) =>
          GlassTokens.of(layer, dark: dark, quality: quality).blurSigma;
      for (final layer in GlassLayer.values) {
        expect(sigma(layer, GlassQuality.full), greaterThan(0), reason: '$layer oscuro=$dark');
        expect(sigma(layer, GlassQuality.flat), 0, reason: '$layer oscuro=$dark');
      }
      expect(sigma(GlassLayer.base, GlassQuality.reduced), 0);
      expect(sigma(GlassLayer.raised, GlassQuality.reduced), 0);
      expect(sigma(GlassLayer.floating, GlassQuality.reduced), greaterThan(0));
    }
  });

  test('sin desenfoque los rellenos son más opacos', () {
    for (final dark in [true, false]) {
      for (final layer in GlassLayer.values) {
        double alpha(GlassQuality quality) => GlassTokens.of(layer, dark: dark, quality: quality).fill.a;
        expect(alpha(GlassQuality.flat), greaterThan(alpha(GlassQuality.full)), reason: '$layer oscuro=$dark');
      }
    }
  });

  test('contrastRatio sigue la fórmula de WCAG', () {
    expect(contrastRatio(Colors.black, Colors.white), closeTo(21, 0.01));
    expect(contrastRatio(Colors.white, Colors.black), closeTo(21, 0.01));
    expect(contrastRatio(Colors.white, Colors.white), 1);
  });

  test('base-vidrio TC-008: el texto se lee sobre cada capa', () {
    for (final (dark, bg, texts) in [
      (true, glassBgDark, [AppPalette.text, AppPalette.muted]),
      (false, glassBgLight, [AppPalette.textLight, AppPalette.mutedLight]),
    ]) {
      for (final layer in GlassLayer.values) {
        for (final quality in [GlassQuality.full, GlassQuality.flat]) {
          final surface = Color.alphaBlend(GlassTokens.of(layer, dark: dark, quality: quality).fill, bg);
          for (final text in texts) {
            expect(contrastRatio(text, surface), greaterThanOrEqualTo(4.5),
                reason: '$text sobre $layer $quality oscuro=$dark');
          }
        }
      }
    }
  });
}
