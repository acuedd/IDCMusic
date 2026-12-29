import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Dónde se pinta el aviso: cada disposición de la web tiene el suyo.
enum PlatformsNoticeStyle {
  /// Barra lateral con textos (ventana ancha).
  sidebar,

  /// Riel de iconos (ventana mediana).
  rail,

  /// Tarjetas sobre Inicio (ventana de teléfono, sin riel).
  banner,
}

/// Avisos fijos de la versión web: en qué plataformas hay app de Acaplayer
/// (hoy solo Android, en Google Play) y el himnario EnUnisono. No se pueden
/// cerrar y solo existen en web.
class PlatformsNotice extends StatelessWidget {
  static const title = 'Disponible en';
  static const platform = 'Android · Google Play';
  static const message = 'Mejor experiencia en la app';
  static const hymnalTitle = '¿Necesitas un himnario?';
  static const hymnalAction = 'Ve con EnUnisono';

  // Verde de Android y los dos degradados: cada tarjeta se reconoce por su color.
  static const _android = Color(0xFF3DDC84);
  static const _appGradient = [Color(0xFF1B7F5A), Color(0xFF0F4C5C)];
  static const _hymnalGradient = [Color(0xFF7B4FD6), Color(0xFFD6457A)];

  final PlatformsNoticeStyle style;

  /// Ancho de la barra lateral que lo aloja.
  final double width;

  /// Abre un enlace; los tests lo sustituyen.
  final Future<void> Function(Uri uri)? open;
  const PlatformsNotice({super.key, required this.style, this.width = 240, this.open});

  Future<void> _open(String url) {
    final uri = Uri.parse(url);
    return open?.call(uri) ?? launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Widget _appCard() => _PromoCard(
        colors: _appGradient,
        icon: Icons.android,
        iconColor: _android,
        eyebrow: title,
        headline: platform,
        caption: message,
        onTap: () => _open(Url.playStore),
      );

  Widget _hymnalCard() => _PromoCard(
        colors: _hymnalGradient,
        icon: Icons.menu_book_rounded,
        iconColor: Colors.white,
        eyebrow: hymnalTitle,
        headline: hymnalAction,
        onTap: () => _open(Url.enUnisono),
      );

  @override
  Widget build(BuildContext context) {
    if (!AppPlatform.isWeb) return const SizedBox.shrink();
    return switch (style) {
      // El riel no acota el ancho de lo que cuelga de él: se fija aquí.
      PlatformsNoticeStyle.sidebar => Container(
          width: width,
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
          child: Column(children: [_appCard(), const SizedBox(height: 10), _hymnalCard()]),
        ),
      PlatformsNoticeStyle.rail => Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 8),
          child: Column(
            children: [
              _RailBadge(
                colors: _appGradient,
                icon: Icons.android,
                iconColor: _android,
                tooltip: '$title $platform',
                onTap: () => _open(Url.playStore),
              ),
              const SizedBox(height: 10),
              _RailBadge(
                colors: _hymnalGradient,
                icon: Icons.menu_book_rounded,
                iconColor: Colors.white,
                tooltip: '$hymnalTitle $hymnalAction',
                onTap: () => _open(Url.enUnisono),
              ),
            ],
          ),
        ),
      PlatformsNoticeStyle.banner => Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Column(children: [_appCard(), const SizedBox(height: 8), _hymnalCard()]),
        ),
    };
  }
}

LinearGradient _gradient(List<Color> colors) =>
    LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors);

/// Icono en un círculo de 34. Con Vidrio lleva el degradado, que es lo que
/// distingue un aviso del otro; en Clásico ese color ya lo pone la tarjeta.
class _Emblem extends StatelessWidget {
  final List<Color> colors;
  final IconData icon;
  final Color iconColor;
  const _Emblem({required this.colors, required this.icon, required this.iconColor});

  @override
  Widget build(BuildContext context) => Container(
        width: 34,
        height: 34,
        decoration: isGlass(context)
            ? BoxDecoration(gradient: _gradient(colors), shape: BoxShape.circle)
            : BoxDecoration(color: Colors.black.withValues(alpha: 0.25), shape: BoxShape.circle),
        child: Icon(icon, size: 20, color: iconColor),
      );
}

/// Tarjeta con icono en círculo, dos líneas y una flecha: con degradado en
/// Clásico y sobre un panel translúcido con Vidrio.
class _PromoCard extends StatelessWidget {
  final List<Color> colors;
  final IconData icon;
  final Color iconColor;
  final String eyebrow;
  final String headline;
  final String? caption;
  final VoidCallback onTap;
  const _PromoCard({
    required this.colors,
    required this.icon,
    required this.iconColor,
    required this.eyebrow,
    required this.headline,
    required this.onTap,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final glass = isGlass(context);
    final radius = BorderRadius.circular(14);
    final strong = glass ? Theme.of(context).colorScheme.onSurface : Colors.white;
    final soft = glass ? AppPalette.mutedOf(context) : Colors.white70;
    final content = InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
        child: Row(
          children: [
            _Emblem(colors: colors, icon: icon, iconColor: iconColor),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eyebrow.toUpperCase(),
                    style: TextStyle(fontSize: 9.5, letterSpacing: 0.6, fontWeight: FontWeight.w700, color: soft),
                  ),
                  const SizedBox(height: 2),
                  Text(headline, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: strong)),
                  if (caption != null) Text(caption!, style: TextStyle(fontSize: 11, color: soft)),
                ],
              ),
            ),
            Icon(Icons.arrow_outward_rounded, size: 16, color: strong),
          ],
        ),
      ),
    );
    if (glass) return GlassSurface(blur: false, borderRadius: radius, child: content);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(decoration: BoxDecoration(gradient: _gradient(colors)), child: content),
    );
  }
}

/// Versión de riel: solo el círculo, con la explicación al pasar el ratón.
class _RailBadge extends StatelessWidget {
  final List<Color> colors;
  final IconData icon;
  final Color iconColor;
  final String tooltip;
  final VoidCallback onTap;
  const _RailBadge({
    required this.colors,
    required this.icon,
    required this.iconColor,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: isGlass(context)
            ? GlassSurface(
                blur: false,
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  onTap: onTap,
                  child: SizedBox.square(
                    dimension: 44,
                    child: Center(child: _Emblem(colors: colors, icon: icon, iconColor: iconColor)),
                  ),
                ),
              )
            : Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: Ink(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(gradient: _gradient(colors)),
                  child: InkWell(onTap: onTap, child: Icon(icon, size: 22, color: iconColor)),
                ),
              ),
      );
}
