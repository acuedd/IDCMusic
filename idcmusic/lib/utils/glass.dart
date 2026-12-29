import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:flutter/material.dart';

/// Estilo de las superficies de la app (Ajustes › Apariencia).
enum VisualStyle { classic, glass }

/// Cómo se ve la portada en el reproductor.
enum CoverStyle { immersive, framed }

/// Altura de una superficie de vidrio sobre el fondo.
enum GlassLayer { base, raised, floating }

/// Cuánto desenfoque se permite el teléfono.
enum GlassQuality {
  /// Las tres capas desenfocan.
  full,

  /// Solo la capa flotante.
  reduced,

  /// Ninguna: rellenos más opacos para conservar la lectura.
  flat,
}

/// Fondo de las pantallas con el estilo Vidrio.
const glassBgDark = Color(0xFF121016);
const glassBgLight = Color(0xFFEFE4D6);

GlassQuality glassQualityFor(PerformanceTier tier) => switch (tier) {
      PerformanceTier.high => GlassQuality.full,
      PerformanceTier.medium => GlassQuality.reduced,
      PerformanceTier.low => GlassQuality.flat,
    };

/// Contraste WCAG entre dos colores opacos, de 1 a 21.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance() + 0.05;
  final lb = b.computeLuminance() + 0.05;
  return la > lb ? la / lb : lb / la;
}

/// Aspecto de una capa de vidrio.
@immutable
class GlassTokens {
  final Color fill;
  final Color border;

  /// 0: la capa no lleva filtro.
  final double blurSigma;
  final List<BoxShadow> shadows;

  const GlassTokens._({
    required this.fill,
    required this.border,
    required this.blurSigma,
    this.shadows = const [],
  });

  factory GlassTokens.of(GlassLayer layer, {required bool dark, GlassQuality quality = GlassQuality.full}) {
    final flat = quality == GlassQuality.flat;
    final blurs = switch (quality) {
      GlassQuality.full => true,
      GlassQuality.reduced => layer == GlassLayer.floating,
      GlassQuality.flat => false,
    };
    return GlassTokens._(
      fill: dark ? _darkFill(layer, flat) : _lightFill(layer, flat),
      border: dark ? _darkBorder(layer) : _lightBorder(layer),
      blurSigma: blurs ? _sigma(layer) : 0,
      shadows: dark ? _darkShadows(layer) : _lightShadows(layer),
    );
  }

  static double _sigma(GlassLayer layer) => switch (layer) {
        GlassLayer.base => 20,
        GlassLayer.raised => 28,
        GlassLayer.floating => 36,
      };

  static Color _darkFill(GlassLayer layer, bool flat) => switch (layer) {
        GlassLayer.base => flat ? const Color(0xFF221F27) : const Color(0x0DFFFFFF),
        GlassLayer.raised => flat ? const Color(0xFF2B2731) : const Color(0x1AFFFFFF),
        GlassLayer.floating => flat ? const Color(0xF01A171E) : const Color(0x9E1A171E),
      };

  /// La base va al 75 % y no al 50 % del mockup: por debajo, el texto
  /// secundario no llega a 4,5:1 sobre el fondo claro.
  static Color _lightFill(GlassLayer layer, bool flat) => switch (layer) {
        GlassLayer.base => flat ? const Color(0xCCFFFFFF) : const Color(0xBFFFFFFF),
        GlassLayer.raised => flat ? const Color(0xF0FFFFFF) : const Color(0xD1FFFFFF),
        GlassLayer.floating => flat ? const Color(0xF5FFFDFA) : const Color(0xCCFFFDFA),
      };

  static Color _darkBorder(GlassLayer layer) => switch (layer) {
        GlassLayer.base => const Color(0x14FFFFFF),
        GlassLayer.raised => const Color(0x24FFFFFF),
        GlassLayer.floating => const Color(0x2EFFFFFF),
      };

  static Color _lightBorder(GlassLayer layer) => switch (layer) {
        GlassLayer.base => const Color(0xB3FFFFFF),
        GlassLayer.raised => const Color(0xE6FFFFFF),
        GlassLayer.floating => const Color(0xF2FFFFFF),
      };

  static List<BoxShadow> _darkShadows(GlassLayer layer) => layer == GlassLayer.floating
      ? const [BoxShadow(color: Color(0x73000000), blurRadius: 32, offset: Offset(0, 12))]
      : const [];

  static List<BoxShadow> _lightShadows(GlassLayer layer) => switch (layer) {
        GlassLayer.base => const [],
        GlassLayer.raised => const [BoxShadow(color: Color(0x1A78461E), blurRadius: 18, offset: Offset(0, 6))],
        GlassLayer.floating => const [BoxShadow(color: Color(0x3878461E), blurRadius: 32, offset: Offset(0, 12))],
      };
}
