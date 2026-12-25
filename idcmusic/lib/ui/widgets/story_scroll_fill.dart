import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// [top] ocupa el alto que deja libre [bottom]; cuando ni con su mínimo caben
/// los dos (pantalla pequeña o letra grande), el conjunto se desplaza en vez
/// de desbordar.
class StoryScrollFill extends StatelessWidget {
  const StoryScrollFill({super.key, required this.top, this.bottom, this.controller});

  /// Controlador del desplazable; con el de una hoja arrastrable, tirar hacia
  /// abajo estando arriba del todo la cierra.
  final ScrollController? controller;

  /// Su mínimo es su alto intrínseco, así que puede llevar `Expanded`.
  final Widget top;

  /// Va con su alto natural.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          controller: controller,
          child: _Fill(viewport: box.maxHeight, children: [top, if (bottom != null) bottom!]),
        ),
      );
}

class _Fill extends MultiChildRenderObjectWidget {
  const _Fill({required this.viewport, required super.children});

  final double viewport;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFill(viewport);

  @override
  void updateRenderObject(BuildContext context, _RenderFill renderObject) => renderObject.viewport = viewport;
}

class _FillParentData extends ContainerBoxParentData<RenderBox> {}

/// Mide [StoryScrollFill.bottom] con un layout real y no con intrínsecos: los
/// de `ListTile` se quedan cortos cuando el título ocupa dos líneas y
/// `LayoutBuilder` no los admite.
class _RenderFill extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _FillParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _FillParentData> {
  _RenderFill(this._viewport);

  double _viewport;
  set viewport(double value) {
    if (value == _viewport) return;
    _viewport = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FillParentData) child.parentData = _FillParentData();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final top = firstChild!;
    final bottom = childAfter(top);
    bottom?.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    final bottomHeight = bottom?.size.height ?? 0;
    final topHeight = math.max(top.getMinIntrinsicHeight(width), _viewport - bottomHeight);
    top.layout(BoxConstraints.tightFor(width: width, height: topHeight));
    if (bottom != null) (bottom.parentData! as _FillParentData).offset = Offset(0, topHeight);
    size = constraints.constrain(Size(width, topHeight + bottomHeight));
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
