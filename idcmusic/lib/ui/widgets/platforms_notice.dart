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

  /// Franja sobre Inicio (ventana de teléfono, sin riel).
  banner,
}

/// Aviso fijo de la versión web: en qué plataformas hay app de Acaplayer
/// (hoy solo Android, en Google Play). No se puede cerrar y solo existe en web.
class PlatformsNotice extends StatelessWidget {
  static const title = 'Disponible en';
  static const platform = 'Android · Google Play';
  static const message = 'Para una mejor experiencia, usa la app Acaplayer de Google Play.';
  static const action = 'Ver en Google Play';

  final PlatformsNoticeStyle style;

  /// Ancho de la barra lateral que lo aloja.
  final double width;

  /// Abre la ficha de Google Play; los tests lo sustituyen.
  final Future<void> Function(Uri uri)? open;
  const PlatformsNotice({super.key, required this.style, this.width = 240, this.open});

  Future<void> _openStore() {
    final uri = Uri.parse(Url.playStore);
    return open?.call(uri) ?? launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    if (!AppPlatform.isWeb) return const SizedBox.shrink();
    return switch (style) {
      PlatformsNoticeStyle.sidebar => _sidebar(context),
      PlatformsNoticeStyle.rail => _rail(context),
      PlatformsNoticeStyle.banner => _banner(context),
    };
  }

  Widget _sidebar(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    // El riel no acota el ancho de lo que cuelga de él: se fija aquí.
    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      child: Material(
        color: AppPalette.surface2Of(context),
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _openStore,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title.toUpperCase(),
                    style: TextStyle(fontSize: 10, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: muted)),
                const SizedBox(height: 6),
                const Row(
                  children: [
                    Icon(Icons.android, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(platform, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(message, style: TextStyle(fontSize: 11, color: muted)),
                const SizedBox(height: 6),
                Text(action,
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.primary)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _rail(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 8),
        child: Tooltip(
          message: '$title $platform',
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _openStore,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(
                children: [
                  Icon(Icons.android, size: 22, color: AppPalette.mutedOf(context)),
                  const SizedBox(height: 2),
                  Text('App Android', style: TextStyle(fontSize: 10, color: AppPalette.mutedOf(context))),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _banner(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      decoration: BoxDecoration(color: AppPalette.surface2Of(context), borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.android, size: 18, color: muted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$title $platform', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(message, style: TextStyle(fontSize: 12, color: muted)),
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                  onPressed: _openStore,
                  child: const Text(action),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
