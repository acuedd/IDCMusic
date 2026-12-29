import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

const _radius = BorderRadius.vertical(top: Radius.circular(28));

/// Abre una hoja inferior sobre la superficie flotante, con su tirador y los
/// huecos del teclado y del área segura ya resueltos. Un contenido que pueda
/// no caber trae su propio desplazamiento: aquí envolverlo rompería las hojas
/// que llenan el alto con un `Expanded`.
///
/// Con [classicRadius], en Clásico la hoja lleva ese radio y el fondo de las
/// hojas anteriores al rediseño, en vez de los de la superficie flotante.
Future<T?> showGlassSheet<T>(BuildContext context,
        {required WidgetBuilder builder,
        bool isScrollControlled = true,
        bool useRootNavigator = false,
        double? classicRadius}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      useRootNavigator: useRootNavigator,
      useSafeArea: true,
      // El fondo, el borde y el tirador los pone la superficie, no el tema.
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: _radius),
      builder: (context) => _GlassSheet(classicRadius: classicRadius, child: Builder(builder: builder)),
    );

class _GlassSheet extends StatelessWidget {
  final double? classicRadius;
  final Widget child;
  const _GlassSheet({this.classicRadius, required this.child});

  @override
  Widget build(BuildContext context) {
    final radius = isGlass(context) ? null : classicRadius;
    return GlassSurface(
      layer: GlassLayer.floating,
      borderRadius: radius == null ? _radius : BorderRadius.vertical(top: Radius.circular(radius)),
      classicColor: radius == null
          ? null
          : AppPalette.isDark(context)
              ? AppPalette.surface
              : AppPalette.surfaceLight,
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [const GlassSheetHandle(), Flexible(child: child)],
          ),
        ),
      ),
    );
  }
}

/// Tirador de las hojas de [showGlassSheet].
class GlassSheetHandle extends StatelessWidget {
  const GlassSheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 6),
        child: Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(color: AppPalette.mutedOf(context), borderRadius: BorderRadius.circular(2)),
          ),
        ),
      );
}
