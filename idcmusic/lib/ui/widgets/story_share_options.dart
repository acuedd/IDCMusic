import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/story_video_options.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Asa, título y para qué sirve la hoja «Compartir como estado».
class StorySheetHeader extends StatelessWidget {
  const StorySheetHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
          width: 36, height: 4, decoration: BoxDecoration(color: muted, borderRadius: BorderRadius.circular(2))),
      const SizedBox(height: 10),
      const Text('Compartir como estado', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 2),
      Text('Imagen para Instagram, Facebook o WhatsApp', style: TextStyle(fontSize: 13, color: muted)),
    ]);
  }
}

/// Vista previa de la tarjeta y chips con las plantillas disponibles:
/// «Devocional» solo con [devotional] y «Con letra» solo con [lyricLines].
/// Ocupa el alto que le den. Con [onChanged] nulo los chips se desactivan.
class StoryStylePicker extends StatelessWidget {
  const StoryStylePicker({
    super.key,
    required this.song,
    required this.style,
    required this.onChanged,
    this.cover,
    this.lyricLines = const [],
    this.choices,
    this.onChoicesChanged,
    this.devotional,
    this.viewport = 0,
  });

  /// Alto mínimo de la vista previa dentro de un [StoryScrollFill].
  static const minPreviewHeight = 160.0;

  /// Alto de la zona desplazable: con audio ([choices]) la vista previa ocupa
  /// al menos la mitad y las opciones que no quepan se desplazan.
  final double viewport;

  final Song song;
  final StoryStyle style;
  final ValueChanged<StoryStyle>? onChanged;
  final ui.Image? cover;
  final List<String> lyricLines;

  /// Lo elegido para el vídeo (mascota, esquina y movimiento de la portada),
  /// que la vista previa muestra; `null` en modo imagen.
  final StoryVideoChoices? choices;

  /// Con mascota, tocar un cuadrante de la vista previa la lleva a esa
  /// esquina (si [style] lo permite); `null` lo desactiva.
  final ValueChanged<StoryVideoChoices>? onChoicesChanged;
  final DevotionalText? devotional;

  @override
  Widget build(BuildContext context) {
    final styles = [
      if (devotional != null) StoryStyle.devotional,
      StoryStyle.dark,
      StoryStyle.light,
      if (lyricLines.isNotEmpty) StoryStyle.lyrics,
    ];
    final onChanged = this.onChanged;
    final video = choices ?? const StoryVideoChoices();
    final mascot = choices?.videoMascot;
    return Column(children: [
      Expanded(
        // `Positioned` no cuenta en los intrínsecos: la vista previa pide solo
        // su mínimo y ocupa lo que sobre.
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: math.max(minPreviewHeight, choices == null ? 0 : viewport / 2)),
          child: Stack(children: [
            Positioned.fill(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: StoryPreviewTapTarget(
                    choices: video,
                    onChanged: mascot == null || !style.mascotMovable ? null : onChoicesChanged,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: FittedBox(
                        // Como el PNG: sin la letra grande ni la negrita del sistema.
                        child: MediaQuery(
                          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling, boldText: false),
                          child: StoryCard(
                            song: song,
                            style: style,
                            cover: cover,
                            lyricLines: lyricLines,
                            mascot: mascot,
                            mascotCorner: video.corner,
                            coverMotion: choices?.motion,
                            animateCover: true,
                            devotional: devotional,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
        for (final s in styles)
          ChoiceChip(
            label: Text(s.label),
            selected: style == s,
            onSelected: onChanged == null ? null : (_) => onChanged(s),
          ),
      ]),
    ]);
  }
}

/// Interruptor del estado con audio y, con él activo, el selector de
/// fragmento, el aviso sobre la duración y las opciones del vídeo (portada,
/// mascota y esquina).
class StoryAudioOptions extends StatelessWidget {
  const StoryAudioOptions({
    super.key,
    required this.enabled,
    required this.withAudio,
    required this.onAudioChanged,
    required this.choices,
    required this.onChoicesChanged,
    this.pickCorner = true,
    this.fragmentPicker,
    this.probing = false,
    this.probeFailed = false,
  });

  /// `false` mientras se crea el estado.
  final bool enabled;
  final bool withAudio;
  final ValueChanged<bool> onAudioChanged;
  final StoryVideoChoices choices;
  final ValueChanged<StoryVideoChoices> onChoicesChanged;

  /// Ver [StoryVideoOptions.pickCorner].
  final bool pickCorner;

  /// `null` cuando no hay fragmento que elegir.
  final Widget? fragmentPicker;

  /// Se está leyendo la duración del canto, o no se pudo leer.
  final bool probing, probeFailed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        // Sin desenfoque: detrás solo está la superficie de la hoja.
        child: GlassSurface(
          blur: false,
          borderRadius: BorderRadius.circular(20),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Con el audio (20 s)'),
              subtitle: const Text('Vídeo para historias con sonido'),
              value: withAudio,
              onChanged: enabled ? onAudioChanged : null,
            ),
            if (withAudio) ...[
              if (fragmentPicker != null) fragmentPicker!,
              if (probing || probeFailed) StoryDurationNote(probing: probing),
              StoryVideoOptions(
                  choices: choices, enabled: enabled, pickCorner: pickCorner, onChanged: onChoicesChanged),
              const SizedBox(height: 8),
            ],
          ]),
        ),
      );
}
