import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';

/// Portada de álbum, artista o canción. Si hay imagen la muestra; si no,
/// genera un degradado con color estable según [seed] y las iniciales de
/// [label], para que dos álbumes sin imagen no se vean iguales.
class CoverArt extends StatelessWidget {
  final String? imageUrl;
  final String label;
  final Object? seed;
  final double size;
  final double radius;
  final bool circle;
  final double? fontSize;

  const CoverArt({
    super.key,
    this.imageUrl,
    required this.label,
    this.seed,
    this.size = 56,
    this.radius = 12,
    this.circle = false,
    this.fontSize,
  });

  static const _palette = [
    [Color(0xFF1F6FB2), Color(0xFF0B2F55)],
    [Color(0xFFB9772A), Color(0xFF5B2E0E)],
    [Color(0xFF3C9A6B), Color(0xFF123D2B)],
    [Color(0xFF8E4FB8), Color(0xFF33184C)],
    [Color(0xFFC2474F), Color(0xFF4E1418)],
    [Color(0xFF2E9BA6), Color(0xFF0F3A40)],
    [Color(0xFF7A8A2E), Color(0xFF2E3610)],
    [Color(0xFF5865C9), Color(0xFF1C2257)],
  ];

  /// Iniciales de hasta dos palabras ("Himnos Vol. 1" → "HV").
  static String initials(String text) {
    final words =
        text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '♪';
    final letters = words.take(2).map((w) => w[0].toUpperCase()).join();
    return letters;
  }

  static List<Color> colorsFor(Object? seed, String label) {
    final h = (seed ?? label).toString().hashCode.abs();
    return _palette[h % _palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final shape = circle
        ? BorderRadius.circular(size / 2)
        : BorderRadius.circular(radius);
    final url = imageUrl ?? '';
    Widget child;
    if (url.isNotEmpty) {
      final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
      child = Utils.image(url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: px,
          cacheHeight: px);
    } else {
      final colors = colorsFor(seed, label);
      child = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight),
        ),
        alignment: Alignment.center,
        child: Text(
          initials(label),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.92),
            fontWeight: FontWeight.w900,
            fontSize: fontSize ?? size * 0.32,
            letterSpacing: 1,
          ),
        ),
      );
    }
    return Semantics(
      image: true,
      label: 'Portada de $label',
      child: ExcludeSemantics(
        child: ClipRRect(
            borderRadius: shape,
            child: SizedBox(width: size, height: size, child: child)),
      ),
    );
  }
}
