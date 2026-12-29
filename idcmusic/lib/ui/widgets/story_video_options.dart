import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/story_options.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/service/story_video_service.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencia con la última posición del interruptor «Con la mascota».
const kStoryWithMascot = 'story_with_mascot';

/// Preferencia con la mascota elegida para el vídeo (`WidgetMascot.key`).
const kStoryMascot = 'story_mascot';

/// Preferencia con la esquina de la mascota (`MascotCorner.key`).
const kStoryMascotCorner = 'story_mascot_corner';

/// Preferencia con el movimiento de la portada (`CoverMotion.key`).
const kStoryCoverMotion = 'story_cover_motion';

/// Mascotas que se pueden poner en el vídeo (sin «Al azar» ni «Sin mascota»).
const kStoryMascots = [WidgetMascot.voice, WidgetMascot.emblem, WidgetMascot.choir];

/// Lo elegido para el vídeo: mascota, su esquina y el movimiento de la portada.
@immutable
class StoryVideoChoices {
  const StoryVideoChoices({
    this.offered = false,
    this.withMascot = false,
    this.mascot = WidgetMascot.voice,
    this.corner = MascotCorner.bottomRight,
    this.motion = CoverMotion.zoom,
  });

  /// Se ofrece la mascota (hay ajustes del widget en la app).
  final bool offered;
  final bool withMascot;

  /// Siempre una de [kStoryMascots].
  final WidgetMascot mascot;
  final MascotCorner corner;
  final CoverMotion motion;

  /// Mascota que va en el vídeo, o `null`.
  WidgetMascot? get videoMascot => offered && withMascot ? mascot : null;

  /// Lee lo recordado; sin preferencia, la mascota del widget ([widgetMascot],
  /// con «Al azar» resuelta para [song]) y, si el widget va sin mascota, el
  /// interruptor apagado y la primera.
  static Future<StoryVideoChoices> load(WidgetMascot? widgetMascot, Song song) async {
    final prefs = await SharedPreferences.getInstance();
    final fromWidget = widgetMascot == null ? null : StoryVideoService.resolveMascot(widgetMascot, song);
    final saved = kStoryMascots.where((m) => m.key == prefs.getString(kStoryMascot)).firstOrNull;
    return StoryVideoChoices(
      offered: widgetMascot != null,
      withMascot: prefs.getBool(kStoryWithMascot) ?? (widgetMascot != null && widgetMascot != WidgetMascot.none),
      mascot: saved ?? (kStoryMascots.contains(fromWidget) ? fromWidget! : kStoryMascots.first),
      corner: MascotCorner.fromKey(prefs.getString(kStoryMascotCorner)),
      motion: CoverMotion.fromKey(prefs.getString(kStoryCoverMotion)),
    );
  }

  StoryVideoChoices copyWith({bool? withMascot, WidgetMascot? mascot, MascotCorner? corner, CoverMotion? motion}) =>
      StoryVideoChoices(
        offered: offered,
        withMascot: withMascot ?? this.withMascot,
        mascot: mascot ?? this.mascot,
        corner: corner ?? this.corner,
        motion: motion ?? this.motion,
      );

  /// Guarda las cuatro elecciones.
  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kStoryWithMascot, withMascot);
    await prefs.setString(kStoryMascot, mascot.key);
    await prefs.setString(kStoryMascotCorner, corner.key);
    await prefs.setString(kStoryCoverMotion, motion.key);
  }
}

/// Controles del vídeo bajo el fragmento: «Portada» (Acercar · Girar · Fija),
/// «Con la mascota», qué mascota y en qué esquina. Cada cambio se guarda.
class StoryVideoOptions extends StatelessWidget {
  const StoryVideoOptions(
      {super.key, required this.choices, required this.onChanged, this.enabled = true, this.pickCorner = true});

  final StoryVideoChoices choices;
  final ValueChanged<StoryVideoChoices> onChanged;
  final bool enabled;

  /// `false` oculta la esquina: el estilo fija el sitio de la mascota.
  final bool pickCorner;

  void _set(StoryVideoChoices next) {
    onChanged(next);
    next.save();
  }

  @override
  Widget build(BuildContext context) {
    final c = choices;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        const Text('Portada', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(width: 12),
        Expanded(
          child: Wrap(spacing: 6, children: [
            for (final m in CoverMotion.values)
              ChoiceChip(
                key: ValueKey('story-motion-${m.key}'),
                label: Text(m.label),
                tooltip: m == CoverMotion.spin ? 'Gira como un disco' : null,
                selected: c.motion == m,
                onSelected: enabled ? (_) => _set(c.copyWith(motion: m)) : null,
              ),
          ]),
        ),
      ]),
      if (c.offered)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Con la mascota'),
          subtitle: Text(c.mascot.label),
          value: c.withMascot,
          onChanged: enabled ? (v) => _set(c.copyWith(withMascot: v)) : null,
        ),
      if (c.offered && c.withMascot)
        Row(children: [
          Expanded(
            child: Wrap(spacing: 6, runSpacing: 4, children: [
              for (final m in kStoryMascots)
                ChoiceChip(
                  key: ValueKey('story-mascot-${m.key}'),
                  label: Text(m.label),
                  selected: c.mascot == m,
                  onSelected: enabled ? (_) => _set(c.copyWith(mascot: m)) : null,
                ),
            ]),
          ),
          if (pickCorner) ...[const SizedBox(width: 8), _cornerGrid(context, c)],
        ]),
    ]);
  }

  /// Marco con un punto por esquina: el lleno es donde va la mascota.
  Widget _cornerGrid(BuildContext context, StoryVideoChoices c) {
    final color = Theme.of(context).colorScheme.onSurface;
    Widget cell(MascotCorner corner) {
      final on = c.corner == corner;
      return Tooltip(
        message: corner.label,
        child: InkWell(
          key: ValueKey('story-corner-${corner.key}'),
          borderRadius: BorderRadius.circular(4),
          onTap: enabled ? () => _set(c.copyWith(corner: corner)) : null,
          child: SizedBox.square(
            dimension: 24,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: on ? 12 : 7,
                height: on ? 12 : 7,
                decoration: BoxDecoration(shape: BoxShape.circle, color: on ? color : color.withValues(alpha: 0.38)),
              ),
            ),
          ),
        ),
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        decoration: BoxDecoration(
          border: Border.all(color: color.withValues(alpha: 0.3)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [cell(MascotCorner.topLeft), cell(MascotCorner.topRight)]),
          Row(mainAxisSize: MainAxisSize.min, children: [cell(MascotCorner.bottomLeft), cell(MascotCorner.bottomRight)]),
        ]),
      ),
      const SizedBox(height: 2),
      Text('Esquina', style: TextStyle(fontSize: 10, color: AppPalette.mutedOf(context))),
    ]);
  }
}

/// Envuelve la vista previa: con [onChanged], un toque en un cuadrante lleva
/// la mascota a esa esquina y lo guarda.
class StoryPreviewTapTarget extends StatelessWidget {
  const StoryPreviewTapTarget({super.key, required this.child, required this.choices, this.onChanged});

  final Widget child;
  final StoryVideoChoices choices;
  final ValueChanged<StoryVideoChoices>? onChanged;

  /// Esquina del cuadrante de [p] dentro de [size].
  static MascotCorner cornerAt(Offset p, Size size) {
    final top = p.dy < size.height / 2, left = p.dx < size.width / 2;
    return top
        ? (left ? MascotCorner.topLeft : MascotCorner.topRight)
        : (left ? MascotCorner.bottomLeft : MascotCorner.bottomRight);
  }

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    if (onChanged == null) return child;
    return LayoutBuilder(
      builder: (context, box) => GestureDetector(
        key: const ValueKey('story-preview-tap'),
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final next = choices.copyWith(corner: cornerAt(d.localPosition, box.biggest));
          onChanged(next);
          next.save();
        },
        child: child,
      ),
    );
  }
}

/// Aviso bajo «Con el audio» mientras se lee la duración ([probing]) o si no
/// se pudo leer.
class StoryDurationNote extends StatelessWidget {
  const StoryDurationNote({super.key, required this.probing});

  final bool probing;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 12, color: AppPalette.mutedOf(context));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: probing
          ? Row(children: [
              const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Text('Leyendo la duración del canto…', style: style),
            ])
          : Text('No se pudo leer la duración: irán los primeros 20 s', style: style),
    );
  }
}
