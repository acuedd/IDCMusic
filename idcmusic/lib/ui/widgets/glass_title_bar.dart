import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Barra de título de las pantallas que se abren encima de otra: botón redondo
/// para volver, título a la izquierda y acciones a la derecha. Va dentro del
/// fondo de la página, como primer elemento, y respeta el área segura.
class GlassTitleBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;

  /// Va debajo del título, en texto secundario.
  final String? subtitle;
  final List<Widget> actions;

  /// `false` en una pestaña o en una pantalla incrustada en otra.
  final bool showBack;

  /// Qué hace el botón; por defecto, cerrar la ruta.
  final VoidCallback? onBack;

  /// Flecha hacia abajo y «Cerrar», para lo que se abre desde abajo.
  final bool closes;

  const GlassTitleBar(
      {super.key,
      required this.title,
      this.subtitle,
      this.actions = const [],
      this.showBack = true,
      this.onBack,
      this.closes = false});

  static const double _height = 60;
  static const double _button = 44;

  @override
  Size get preferredSize => const Size.fromHeight(_height);

  void _pop(BuildContext context) {
    FocusScope.of(context).unfocus();
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    final subtitle = this.subtitle;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Los iconos de la barra de estado, como los pondría un `AppBar`.
      value: AppPalette.isDark(context) ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: SafeArea(
        bottom: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _height),
          child: Padding(
            padding: EdgeInsets.fromLTRB(showBack ? 16 : 20, 8, 8, 8),
            child: Row(children: [
              if (showBack) ...[
                // Sin desenfoque: detrás solo están las luces del fondo.
                GlassSurface(
                  blur: false,
                  borderRadius: BorderRadius.circular(_button / 2),
                  child: SizedBox.square(
                    dimension: _button,
                    child: IconButton(
                      tooltip: closes ? 'Cerrar' : 'Atrás',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(width: _button, height: _button),
                      icon: Icon(closes ? Icons.keyboard_arrow_down_rounded : Icons.arrow_back_rounded,
                          size: closes ? 28 : 22, color: color),
                      onPressed: onBack ?? () => _pop(context),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title.isNotEmpty)
                      Semantics(
                        header: true,
                        child: Text(title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.3, color: color)),
                      ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: mutedOnAmbientOf(context))),
                    ],
                  ],
                ),
              ),
              IconTheme.merge(
                data: IconThemeData(color: color),
                child: Row(mainAxisSize: MainAxisSize.min, children: actions),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
