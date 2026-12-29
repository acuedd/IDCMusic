import 'dart:io';
import 'dart:math' as math;

import 'package:church_of_christ/model/sheet_music_model.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Partitura en imagen a pantalla completa, con zoom hasta 5×. Siempre sobre
/// fondo oscuro, para que la hoja destaque igual en los dos temas.
class SheetMusicPage extends StatefulWidget {
  final SheetMusic sheet;
  final String title;

  const SheetMusicPage({super.key, required this.sheet, required this.title});

  static Future<void> open(BuildContext context, SheetMusic sheet, String title) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => SheetMusicPage(sheet: sheet, title: title)));

  @override
  State<SheetMusicPage> createState() => _SheetMusicPageState();
}

class _SheetMusicPageState extends State<SheetMusicPage> {
  static const _background = Color(0xFF0E0C11);
  static const _maxScale = 5.0;

  final _zoom = TransformationController();
  late final _provider = FileImage(File(widget.sheet.path));
  late final _listener = ImageStreamListener(_onImage, onError: (_, __) {
    if (mounted) setState(() => _failed = true);
  });
  ImageStream? _stream;

  /// Tamaño de la hoja; null mientras no se ha abierto.
  Size? _imageSize;
  bool _failed = false;
  bool _touched = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stream ??= _provider.resolve(createLocalImageConfiguration(context))..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _zoom.dispose();
    super.dispose();
  }

  void _onImage(ImageInfo info, bool _) {
    final size = Size(info.image.width.toDouble(), info.image.height.toDouble());
    info.dispose();
    if (mounted) setState(() => _imageSize = size);
  }

  void _onGesture() {
    if (!_touched) setState(() => _touched = true);
  }

  /// Alterna entre la hoja a todo el ancho, desde su primer renglón (o
  /// centrada, si cabe entera), y el tamaño inicial. [area] es el hueco de la hoja sin ampliar.
  void _onDoubleTap(Rect area) {
    _onGesture();
    final image = _imageSize;
    if (image == null) return;
    // Una hoja pequeña se muestra a su tamaño, sin estirarla.
    final shown = applyBoxFit(BoxFit.scaleDown, image, area.size).destination;
    final scale = math.min(area.width / shown.width, _maxScale);
    final atWidth = (_zoom.value.getMaxScaleOnAxis() - scale).abs() < 0.01;
    // Si la hoja ya ocupa el ancho sin ampliar, no hay otro tamaño al que ir.
    final fitsAtStart = (scale - 1).abs() < 0.01;
    if (atWidth || fitsAtStart) {
      _zoom.value = Matrix4.identity();
      return;
    }
    final sheet = Alignment.center.inscribe(shown, area);
    final top = math.max(area.top, area.center.dy - shown.height * scale / 2);
    _zoom.value = Matrix4.identity()
      ..translateByDouble(area.center.dx * (1 - scale), top - sheet.top * scale, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  /// El tema de la app en oscuro, aunque esté en claro.
  static ThemeData _dark(ThemeData theme) => theme.brightness == Brightness.dark
      ? theme
      : theme.copyWith(
          brightness: Brightness.dark,
          colorScheme:
              theme.colorScheme.copyWith(brightness: Brightness.dark, onSurface: AppPalette.text));

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.paddingOf(context);
    final bar = GlassTitleBar(title: widget.title, subtitle: 'Partitura');
    // La barra crece con la letra del sistema.
    final barHeight = MediaQuery.textScalerOf(context).scale(bar.preferredSize.height);
    return Theme(
      data: _dark(Theme.of(context)),
      child: Scaffold(
        backgroundColor: _background,
        body: LayoutBuilder(builder: (context, constraints) {
          final size = constraints.biggest;
          final top = insets.top + math.max(barHeight, bar.preferredSize.height) + 8;
          final area = Rect.fromLTRB(0, top, size.width, math.max(top + 1, size.height - insets.bottom));
          return Stack(fit: StackFit.expand, children: [
            GestureDetector(
              onDoubleTap: () => _onDoubleTap(area),
              child: InteractiveViewer(
                transformationController: _zoom,
                minScale: 1,
                maxScale: _maxScale,
                onInteractionStart: (_) => _onGesture(),
                // Sin ampliar, la hoja empieza debajo de la barra; ampliada, pasa por detrás.
                child: Padding(
                  padding: EdgeInsets.only(top: area.top, bottom: insets.bottom),
                  child: Center(
                    child: Image(
                      image: _provider,
                      fit: BoxFit.contain,
                      semanticLabel: 'Partitura de ${widget.title}',
                      errorBuilder: (_, __, ___) =>
                          const Text('No se pudo abrir la imagen', style: TextStyle(color: Colors.white70)),
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: _Veil(borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)), child: bar),
            ),
            if (_imageSize != null && !_failed && !_touched)
              Positioned(
                left: 16,
                right: 16,
                bottom: insets.bottom + 16,
                child: const IgnorePointer(child: Center(child: _Hint())),
              ),
          ]);
        }),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint();

  @override
  Widget build(BuildContext context) => _Veil(
        borderRadius: BorderRadius.circular(20),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text('Pellizca para ampliar · toca dos veces para ajustar al ancho',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppPalette.text)),
        ),
      );
}

/// Vidrio oscurecido: detrás puede quedar la hoja blanca y el texto claro no
/// se leería solo con el relleno de la capa.
class _Veil extends StatelessWidget {
  final BorderRadius borderRadius;
  final Widget child;
  const _Veil({required this.borderRadius, required this.child});

  @override
  Widget build(BuildContext context) => GlassSurface(
        layer: GlassLayer.floating,
        borderRadius: borderRadius,
        child: ColoredBox(color: _SheetMusicPageState._background.withValues(alpha: 0.6), child: child),
      );
}
