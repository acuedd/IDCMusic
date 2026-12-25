import 'dart:ui' as ui;

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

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
    this.mascot,
    this.devotional,
  });

  /// Alto mínimo de la vista previa dentro de un [StoryScrollFill].
  static const minPreviewHeight = 160.0;

  final Song song;
  final StoryStyle style;
  final ValueChanged<StoryStyle>? onChanged;
  final ui.Image? cover;
  final List<String> lyricLines;
  final WidgetMascot? mascot;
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
    return Column(children: [
      Expanded(
        // `Positioned` no cuenta en los intrínsecos: la vista previa pide solo
        // su mínimo y ocupa lo que sobre.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: minPreviewHeight),
          child: Stack(children: [
            Positioned.fill(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 16,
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
                          devotional: devotional,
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
      const SizedBox(height: 16),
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

/// Interruptores del estado con audio y, con él activo, el selector de
/// fragmento, el aviso sobre la duración y la mascota.
class StoryAudioOptions extends StatelessWidget {
  const StoryAudioOptions({
    super.key,
    required this.enabled,
    required this.withAudio,
    required this.onAudioChanged,
    required this.withMascot,
    required this.onMascotChanged,
    this.fragmentPicker,
    this.probing = false,
    this.probeFailed = false,
    this.mascot,
  });

  /// `false` mientras se crea el estado.
  final bool enabled;
  final bool withAudio;
  final ValueChanged<bool> onAudioChanged;
  final bool withMascot;
  final ValueChanged<bool> onMascotChanged;

  /// `null` cuando no hay fragmento que elegir.
  final Widget? fragmentPicker;

  /// Se está leyendo la duración del canto, o no se pudo leer.
  final bool probing, probeFailed;

  /// Mascota que se ofrece; `null` no muestra su interruptor.
  final WidgetMascot? mascot;

  @override
  Widget build(BuildContext context) {
    final note = TextStyle(fontSize: 12, color: AppPalette.mutedOf(context));
    return Column(mainAxisSize: MainAxisSize.min, children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Con el audio (20 s)'),
        subtitle: const Text('Vídeo para historias con sonido'),
        value: withAudio,
        onChanged: enabled ? onAudioChanged : null,
      ),
      if (withAudio) ...[
        if (fragmentPicker != null) fragmentPicker!,
        if (probing)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Text('Leyendo la duración del canto…', style: note),
            ]),
          ),
        if (probeFailed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('No se pudo leer la duración: irán los primeros 20 s', style: note),
          ),
        if (mascot != null)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Con la mascota'),
            subtitle: Text(mascot!.label),
            value: withMascot,
            onChanged: enabled ? onMascotChanged : null,
          ),
      ],
    ]);
  }
}
