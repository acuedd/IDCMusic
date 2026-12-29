import 'package:church_of_christ/model/equalizer_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/equalizer.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Ecualizador del dispositivo (solo Android) en tres paneles: activar, ajustes
/// predefinidos y bandas.
class EqualizerPage extends StatelessWidget {
  final EqualizerModel model;

  /// `false` si se abre desde el reproductor completo: tocar el mini
  /// reproductor apilaría otro encima.
  final bool showMiniPlayer;
  const EqualizerPage({super.key, required this.model, this.showMiniPlayer = true});

  /// Abre la pantalla si el motor tiene ecualizador; si no, no hace nada.
  static void open(BuildContext context, {bool showMiniPlayer = true}) {
    final eq = context.read<SongModel>().equalizer;
    if (eq == null) return;
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => EqualizerPage(model: eq, showMiniPlayer: showMiniPlayer)));
  }

  @override
  Widget build(BuildContext context) => showMiniPlayer
      ? AmbientPage(child: _content(context))
      : Scaffold(body: AmbientBackground(child: ReadableWidth(child: _content(context))));

  Widget _content(BuildContext context) {
    // Sobre el fondo claro de Vidrio el acento no se lee bien.
    final onLightGlass = isGlass(context) && !AppPalette.isDark(context);
    return Column(children: [
      GlassTitleBar(title: 'Ecualizador', actions: [
        TextButton(
          style: onLightGlass
              ? TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface)
              : null,
          onPressed: () {
            Haptics.medium();
            model.reset();
          },
          child: const Text('Restablecer'),
        ),
      ]),
      Expanded(
        child: ListenableBuilder(
          listenable: model,
          builder: (context, _) => ListView(
            padding: EdgeInsets.only(top: 8, bottom: AmbientPage.bottomPadding(context)),
            children: [
              _Panel(
                child: SwitchListTile(
                  title: const Text('Activar ecualizador', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Se aplica a todo lo que suena en la app'),
                  value: model.enabled,
                  onChanged: (v) {
                    Haptics.select();
                    model.setEnabled(v);
                  },
                ),
              ),
              const SettingsGroupTitle('Ajustes'),
              _Panel(padding: const EdgeInsets.fromLTRB(14, 10, 14, 10), child: _Presets(model)),
              const SettingsGroupTitle('Bandas'),
              _Panel(
                layer: GlassLayer.raised,
                padding: const EdgeInsets.fromLTRB(8, 18, 8, 16),
                child: _Bands(model),
              ),
            ],
          ),
        ),
      ),
    ]);
  }
}

/// Sin desenfoque: detrás solo están las luces del fondo.
class _Panel extends StatelessWidget {
  final GlassLayer layer;
  final EdgeInsets padding;
  final Widget child;
  const _Panel({this.layer = GlassLayer.base, this.padding = EdgeInsets.zero, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: GlassSurface(
          layer: layer,
          blur: false,
          borderRadius: BorderRadius.circular(26),
          padding: padding,
          child: child,
        ),
      );
}

class _Presets extends StatelessWidget {
  final EqualizerModel model;
  const _Presets(this.model);

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: Wrap(spacing: 8, runSpacing: 4, children: [
          for (final p in EqPreset.values)
            ChoiceChip(
              label: Text(p.label),
              selected: model.preset == p,
              onSelected: model.enabled
                  ? (_) {
                      Haptics.select();
                      model.applyPreset(p);
                    }
                  : null,
            ),
          // Solo informa: aparece al mover una banda a mano.
          if (model.preset == null)
            ChoiceChip(
              label: const Text('Personalizado'),
              selected: true,
              onSelected: model.enabled ? (_) {} : null,
            ),
        ]),
      );
}

class _Bands extends StatelessWidget {
  final EqualizerModel model;
  const _Bands(this.model);

  static const double _height = 290;

  /// «+3», «−2,5», «0». Solo para mostrar.
  static String _gain(double g) {
    final value = g.abs().toStringAsFixed(1);
    if (value == '0.0') return '0';
    final shown = value.endsWith('.0') ? value.substring(0, value.length - 2) : value.replaceFirst('.', ',');
    return '${g > 0 ? '+' : '−'}$shown';
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    final params = model.params;
    if (params == null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Reproduce una canción para ajustar las bandas.',
          textAlign: TextAlign.center,
          style: TextStyle(color: muted),
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final gainStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w800,
      color: AppPalette.isDark(context) ? AppPalette.accentOnOf(context) : scheme.onSurface,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final rail = scheme.onSurface.withValues(alpha: 0.18);
    return Opacity(
      opacity: model.enabled ? 1 : 0.45,
      child: SliderTheme(
        // Los mismos colores desactivado: de atenuar se encarga la opacidad.
        data: SliderTheme.of(context).copyWith(
          trackHeight: 6,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11, disabledThumbRadius: 11),
          tickMarkShape: SliderTickMarkShape.noTickMark,
          activeTrackColor: scheme.secondary,
          disabledActiveTrackColor: scheme.secondary,
          inactiveTrackColor: rail,
          disabledInactiveTrackColor: rail,
          thumbColor: AppPalette.text,
          disabledThumbColor: AppPalette.text,
        ),
        child: SizedBox(
          height: _height,
          child: Row(children: [
            for (var i = 0; i < params.centerHz.length; i++)
              Expanded(
                child: Column(children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Text(_gain(model.gains[i]), style: gainStyle)),
                  Expanded(
                    child: RotatedBox(
                      quarterTurns: 3,
                      child: Slider(
                        value: model.gains[i],
                        min: params.minDb,
                        max: params.maxDb,
                        divisions: ((params.maxDb - params.minDb) * 2).round().clamp(1, 120),
                        semanticFormatterCallback: (v) => '${formatHz(params.centerHz[i])}: ${_gain(v)} dB',
                        onChanged: model.enabled ? (v) => model.setBandGain(i, v) : null,
                      ),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(formatHz(params.centerHz[i]),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: muted)),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
