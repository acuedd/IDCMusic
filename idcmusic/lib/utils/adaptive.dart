import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A partir de este lado corto la pantalla se trata como tableta.
const double kTabletShortestSide = 600;

bool isTablet(Size size) => size.shortestSide >= kTabletShortestSide;

/// Anchos de ventana desde los que cambia la disposición.
const double kMediumMinWidth = 600;
const double kExpandedMinWidth = 1000;

/// Clase de ventana por ancho: decide la disposición (navegación, columnas).
/// Un iPad en Split View estrecho es [compact], como un teléfono.
enum WindowClass { compact, medium, expanded }

///
/// En web nunca es [compact]: la navegación es la de tableta (riel lateral)
/// también en una ventana estrecha. [web] nulo pregunta a la plataforma.
WindowClass windowClassOf(double width, {bool? web}) {
  if (width >= kExpandedMinWidth) return WindowClass.expanded;
  if (width >= kMediumMinWidth || (web ?? AppPlatform.isWeb)) return WindowClass.medium;
  return WindowClass.compact;
}

WindowClass windowClassFor(BuildContext context) => windowClassOf(MediaQuery.sizeOf(context).width);

/// Lo que el shell de pestañas ofrece a sus páginas. Las que se abren encima
/// con `Navigator.push` no lo tienen y siguen con su propio mini reproductor.
class ShellScope extends InheritedWidget {
  /// El shell ya muestra el mini reproductor: la página no debe repetirlo.
  final bool hostsMiniPlayer;
  const ShellScope({super.key, required this.hostsMiniPlayer, required super.child});

  static ShellScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ShellScope>();

  /// Si el shell que contiene [context] ya muestra el mini reproductor.
  static bool hostsPlayer(BuildContext context) => maybeOf(context)?.hostsMiniPlayer ?? false;

  @override
  bool updateShouldNotify(ShellScope oldWidget) => hostsMiniPlayer != oldWidget.hostsMiniPlayer;
}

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
