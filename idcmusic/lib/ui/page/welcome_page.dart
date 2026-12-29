import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Aviso de primera ejecución (también se abre desde Inicio con [popRoute]).
/// Pantalla única y sobria: logo, tres puntos breves y un botón fijo abajo.
class WelcomeScreen extends StatelessWidget {
  final bool popRoute;
  const WelcomeScreen({super.key, this.popRoute = false});

  static const List<_WelcomeItem> _items = [
    _WelcomeItem(
      icon: Icons.volunteer_activism_outlined,
      title: 'Gratis y sin ánimo de lucro',
      body: 'No ganamos dinero con esta app. Los derechos de cada canción '
          'pertenecen a sus autores y asociados; no pretendemos adueñarnos de ellos.',
    ),
    _WelcomeItem(
      icon: Icons.cloud_off_outlined,
      title: 'No alojamos el audio',
      body: 'No guardamos la música en nuestros servidores: reunimos canciones '
          'a capela que sus creadores ya publicaron de forma abierta.',
    ),
    _WelcomeItem(
      icon: Icons.flag_outlined,
      title: '¿Algo no debería estar aquí?',
      body: 'Si una canción infringe derechos de autor o no tiene permiso para '
          'compartirse, repórtala desde General › Acerca de › Información de la app y la retiraremos.',
    ),
  ];

  void _continuar(BuildContext context) {
    if (popRoute) {
      Navigator.pop(context);
    } else {
      goToIndex(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = mutedOnAmbientOf(context);

    return Scaffold(
      body: AmbientBackground(child: ReadableWidth(child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 32, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.asset('assets/icons/acamusic.png', width: 96, height: 96),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Acaplayer',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Música cristiana a capela',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: muted),
                    ),
                    const SizedBox(height: 28),
                    for (final item in _items) ...[
                      _WelcomeCard(item: item),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.secondary,
                    foregroundColor: theme.colorScheme.onSecondary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  onPressed: () => _continuar(context),
                  child: const Text('Entendido, empezar'),
                ),
              ),
            ),
          ],
        ),
      ))),
    );
  }
}

class _WelcomeItem {
  final IconData icon;
  final String title;
  final String body;
  const _WelcomeItem({required this.icon, required this.title, required this.body});
}

class _WelcomeCard extends StatelessWidget {
  final _WelcomeItem item;
  const _WelcomeCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Sin desenfoque: detrás solo están las luces del fondo.
    return GlassSurface(
      blur: false,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(item.icon, color: AppPalette.accentOnOf(context), size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.body,
                  style: TextStyle(fontSize: 14, height: 1.4, color: AppPalette.mutedOf(context)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
