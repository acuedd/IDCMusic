import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Clave de preferencias: el aviso de la app de Google Play ya se cerró.
const kWebAppBannerDismissed = 'webAppBannerDismissed';

/// Aviso de la versión web: la app de Google Play ofrece más (descargas,
/// widget, Android Auto). Solo se pinta en web y hasta que se cierra.
class WebAppBanner extends StatefulWidget {
  /// Abre la ficha de Google Play; los tests lo sustituyen.
  final Future<void> Function(Uri uri)? open;
  const WebAppBanner({super.key, this.open});

  @override
  State<WebAppBanner> createState() => _WebAppBannerState();
}

class _WebAppBannerState extends State<WebAppBanner> {
  late bool _visible =
      AppPlatform.isWeb && !(StorageManager.sharedPreferences.getBool(kWebAppBannerDismissed) ?? false);

  Future<void> _openStore() {
    final uri = Uri.parse(Url.playStore);
    return widget.open?.call(uri) ?? launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _dismiss() {
    StorageManager.sharedPreferences.setBool(kWebAppBannerDismissed, true);
    setState(() => _visible = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final muted = AppPalette.mutedOf(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(color: AppPalette.surface2Of(context), borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Icon(Icons.phone_android, size: 18, color: muted),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Para una mejor experiencia, usa la app Acaplayer de Google Play.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                  onPressed: _openStore,
                  child: const Text('Ver en Google Play'),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Cerrar',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close, size: 18, color: muted),
            onPressed: _dismiss,
          ),
        ],
      ),
    );
  }
}
