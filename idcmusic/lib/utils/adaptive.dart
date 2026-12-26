import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A partir de este lado corto la pantalla se trata como tableta.
const double kTabletShortestSide = 600;

bool isTablet(Size size) => size.shortestSide >= kTabletShortestSide;

/// Orientaciones permitidas: en teléfono solo vertical; en tableta, todas
/// (lista vacía).
List<DeviceOrientation> orientationsFor(Size size) =>
    isTablet(size) ? const [] : const [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown];

/// Aplica [orientationsFor] según el tamaño de la ventana, también si cambia
/// (plegables, pantalla dividida).
class AdaptiveOrientation extends StatefulWidget {
  final Widget child;
  const AdaptiveOrientation({super.key, required this.child});

  @override
  State<AdaptiveOrientation> createState() => _AdaptiveOrientationState();
}

class _AdaptiveOrientationState extends State<AdaptiveOrientation> {
  bool? _tablet;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    if (size.isEmpty || isTablet(size) == _tablet) return;
    _tablet = isTablet(size);
    SystemChrome.setPreferredOrientations(orientationsFor(size));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Ancho máximo del contenido de lectura y listas.
const double kMaxContentWidth = 840;

/// Columnas de una rejilla de portadas de unos 200 px; en teléfono, 2.
int gridColumns(double width) => (width / 200).floor().clamp(2, 6);

/// Centra [child] y lo limita a [maxWidth]. En pantallas estrechas no cambia
/// nada: mantiene las restricciones y solo añade márgenes laterales.
class ReadableWidth extends StatelessWidget {
  final double maxWidth;
  final Widget child;
  const ReadableWidth({super.key, this.maxWidth = kMaxContentWidth, required this.child});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final side = box.maxWidth.isFinite && box.maxWidth > maxWidth ? (box.maxWidth - maxWidth) / 2 : 0.0;
        return Padding(padding: EdgeInsets.symmetric(horizontal: side), child: child);
      });
}
