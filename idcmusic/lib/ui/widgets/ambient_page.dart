import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Pestaña, o página que se abre encima de una: fondo ambiental a toda la
/// ventana (en una pestaña, el del shell), contenido al ancho de lectura y el mini reproductor flotando al
/// pie, si no lo pone ya el shell. El contenido pasa por debajo de él: lo que se desplace debe terminar
/// con [bottomPadding].
class AmbientPage extends StatelessWidget {
  /// Ancho máximo del contenido; `double.infinity` para ocupar la ventana.
  final double maxWidth;
  final Widget? floatingActionButton;
  final Widget child;
  const AmbientPage(
      {super.key, this.maxWidth = kMaxContentWidth, this.floatingActionButton, required this.child});

  /// Margen para que el último elemento no quede bajo el mini reproductor.
  /// Con un `context` de dentro de la página.
  static double bottomPadding(BuildContext context) => MediaQuery.paddingOf(context).bottom + 24;

  @override
  Widget build(BuildContext context) {
    final showPlayer = context.select<SongModel, bool>((m) => m.hasSongs) && !ShellScope.hostsPlayer(context);
    return Scaffold(
      backgroundColor: PageBackground.clearColorOf(context),
      extendBody: true,
      floatingActionButton: floatingActionButton,
      body: PageBackground(child: ReadableWidth(maxWidth: maxWidth, child: child)),
      bottomNavigationBar: showPlayer
          ? BottomAppBar(
              color: isGlass(context) ? Colors.transparent : null,
              elevation: 0,
              padding: EdgeInsets.zero,
              child: PlayerWidget(context.read<SongModel>()),
            )
          : null,
    );
  }
}

/// Color del texto secundario que va directo sobre el fondo. En Vidrio claro
/// el gris habitual no llega a 4,5:1 sobre las luces.
Color mutedOnAmbient(BuildContext context) =>
    isGlass(context) && !AppPalette.isDark(context) ? AppPalette.textLight : AppPalette.mutedOf(context);
