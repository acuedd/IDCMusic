import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';

/// Las acciones de una pantalla, flotando al pie: la principal en acento y, a
/// su izquierda, una secundaria opcional.
class BottomActionBar extends StatelessWidget {
  final Widget primary;
  final Widget? secondary;
  const BottomActionBar({super.key, required this.primary, this.secondary});

  @override
  Widget build(BuildContext context) {
    final secondary = this.secondary;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: GlassSurface(
          layer: GlassLayer.floating,
          borderRadius: BorderRadius.circular(28),
          padding: const EdgeInsets.all(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              if (secondary != null) ...[Expanded(child: secondary), const SizedBox(width: 8)],
              Expanded(child: primary),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Contenido de una `AmbientPage` con un [BottomActionBar] encima. La lista
/// pasa por debajo y termina con `AmbientPage.bottomPadding`, que aquí ya
/// cuenta el alto de la barra; los avisos salen por encima de ella.
class ActionBarBody extends StatelessWidget {
  /// Para avisar desde fuera de [child].
  final GlobalKey<ScaffoldMessengerState>? messengerKey;
  final Widget bar;
  final Widget child;
  const ActionBarBody({super.key, this.messengerKey, required this.bar, required this.child});

  @override
  Widget build(BuildContext context) => ScaffoldMessenger(
        key: messengerKey,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          body: child,
          bottomNavigationBar: bar,
        ),
      );
}
