import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/metronome_model.dart';
import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/bottom_action_bar.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/labeled_action_button.dart';
import 'package:church_of_christ/ui/widgets/metronome_beats.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Metrónomo: tempo, compás y aviso del pulso. Solo marca mientras está
/// abierta y la app a la vista.
class MetronomePage extends StatelessWidget {
  /// Tempo y compás del canto desde el que se abre; sin ellos, los recordados.
  final int? initialBpm;
  final TimeSignature? initialMeter;

  @visibleForTesting
  final MetronomeModel Function()? createModel;

  const MetronomePage({super.key, this.initialBpm, this.initialMeter, this.createModel});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider<MetronomeModel>(
        create: (_) => (createModel?.call() ?? MetronomeModel(prefs: StorageManager.sharedPreferences))
          ..applyInitial(bpm: initialBpm, meter: initialMeter),
        child: const _StopWhenHidden(
          child: AmbientPage(
            child: ActionBarBody(
              bar: _Actions(),
              child: Column(children: [
                GlassTitleBar(title: 'Metrónomo'),
                Expanded(child: _Settings()),
              ]),
            ),
          ),
        ),
      );
}

/// Detiene el metrónomo al pasar la app a segundo plano.
class _StopWhenHidden extends StatefulWidget {
  final Widget child;
  const _StopWhenHidden({required this.child});

  @override
  State<_StopWhenHidden> createState() => _StopWhenHiddenState();
}

class _StopWhenHiddenState extends State<_StopWhenHidden> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    final model = context.read<MetronomeModel>();
    _lifecycle = AppLifecycleListener(onHide: model.stop);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Settings extends StatelessWidget {
  const _Settings();

  @override
  Widget build(BuildContext context) {
    final model = context.watch<MetronomeModel>();
    return ListView(
      padding: EdgeInsets.fromLTRB(12, 8, 12, AmbientPage.bottomPadding(context)),
      children: [
        // Sin desenfoque: detrás solo están las luces del fondo.
        GlassSurface(
          layer: GlassLayer.raised,
          blur: false,
          borderRadius: BorderRadius.circular(26),
          padding: const EdgeInsets.fromLTRB(12, 24, 12, 12),
          child: _Tempo(model),
        ),
        const SizedBox(height: 12),
        GlassSurface(
          blur: false,
          borderRadius: BorderRadius.circular(26),
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _Choices<TimeSignature>(
              title: 'Compás',
              values: TimeSignature.values,
              selected: model.meter,
              labelOf: (m) => m.label,
              onSelected: model.setMeter,
            ),
            const SizedBox(height: 16),
            _Choices<MetronomeCue>(
              title: 'Aviso del pulso',
              values: model.cues,
              selected: model.cue,
              labelOf: (c) => c.label,
              onSelected: model.setCue,
            ),
          ]),
        ),
      ],
    );
  }
}

class _Tempo extends StatelessWidget {
  final MetronomeModel model;
  const _Tempo(this.model);

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Column(children: [
      MetronomeBeats(beats: model.meter.beats, active: model.beat?.index),
      const SizedBox(height: 16),
      Row(children: [
        _step('Bajar tempo', Icons.remove_rounded, onSurface, -1),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(children: [
              Text('${model.bpm}',
                  style: TextStyle(
                    fontSize: 72,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -2,
                    color: onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  )),
              Text('BPM · ${model.tempoName}',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: AppPalette.mutedOf(context))),
            ]),
          ),
        ),
        _step('Subir tempo', Icons.add_rounded, onSurface, 1),
      ]),
      const SizedBox(height: 8),
      Slider(
        value: model.bpm.toDouble(),
        min: SongMusicData.minBpm.toDouble(),
        max: SongMusicData.maxBpm.toDouble(),
        semanticFormatterCallback: (v) => '${v.round()} BPM',
        onChanged: (v) => model.setBpm(v.round()),
      ),
    ]);
  }

  Widget _step(String label, IconData icon, Color color, int by) => IconButton(
        tooltip: label,
        iconSize: 32,
        color: color,
        icon: Icon(icon),
        onPressed: () => model.setBpm(model.bpm + by),
      );
}

/// Un grupo de opciones excluyentes con su título.
class _Choices<T> extends StatelessWidget {
  final String title;
  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;
  const _Choices(
      {required this.title,
      required this.values,
      required this.selected,
      required this.labelOf,
      required this.onSelected});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Semantics(
          header: true,
          child: Text(title,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppPalette.mutedOf(context))),
        ),
        const SizedBox(height: 4),
        Wrap(spacing: 8, children: [
          for (final v in values)
            ChoiceChip(label: Text(labelOf(v)), selected: v == selected, onSelected: (_) => onSelected(v)),
        ]),
      ]);
}

class _Actions extends StatelessWidget {
  const _Actions();

  @override
  Widget build(BuildContext context) {
    final playing = context.select<MetronomeModel, bool>((m) => m.playing);
    final model = context.read<MetronomeModel>();
    const size = Size(0, 48);
    return BottomActionBar(
      secondary: LabeledActionButton(
        icon: Icons.touch_app_outlined,
        label: 'Marcar tempo',
        style: OutlinedButton.styleFrom(
          minimumSize: size,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          foregroundColor: Theme.of(context).colorScheme.onSurface,
        ),
        onPressed: model.tap,
      ),
      primary: LabeledActionButton(
        icon: playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
        label: playing ? 'Detener' : 'Iniciar',
        filled: true,
        style: FilledButton.styleFrom(minimumSize: size),
        onPressed: model.toggle,
      ),
    );
  }
}
