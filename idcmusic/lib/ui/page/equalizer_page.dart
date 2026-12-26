import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/model/equalizer_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/equalizer.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Ecualizador del dispositivo (solo Android): activar, presets y bandas.
class EqualizerPage extends StatelessWidget {
  final EqualizerModel model;
  const EqualizerPage({super.key, required this.model});

  /// Abre la pantalla si el motor tiene ecualizador; si no, no hace nada.
  static void open(BuildContext context) {
    final eq = context.read<SongModel>().equalizer;
    if (eq == null) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => EqualizerPage(model: eq)));
  }

  static String _db(double g) => '${g > 0 ? '+' : ''}${g.toStringAsFixed(g.abs() < 10 ? 1 : 0)} dB';

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ecualizador'),
        actions: [
          TextButton(
            onPressed: () {
              Haptics.medium();
              model.reset();
            },
            child: const Text('Restablecer'),
          ),
        ],
      ),
      body: ReadableWidth(child: ListenableBuilder(
        listenable: model,
        builder: (context, _) {
          final params = model.params;
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              SwitchListTile(
                title: const Text('Activar ecualizador'),
                subtitle: const Text('Se aplica a todo lo que suena en la app'),
                value: model.enabled,
                onChanged: (v) {
                  Haptics.select();
                  model.setEnabled(v);
                },
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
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
                    if (model.preset == null) const Chip(label: Text('Personalizado')),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (params == null)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Reproduce una canción para ajustar las bandas.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: muted),
                  ),
                )
              else
                SizedBox(
                  height: 300,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (var i = 0; i < params.centerHz.length; i++)
                        Expanded(
                          child: Column(
                            children: [
                              Text(_db(model.gains[i]),
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: [FontFeature.tabularFigures()])),
                              Expanded(
                                child: RotatedBox(
                                  quarterTurns: 3,
                                  child: Slider(
                                    value: model.gains[i],
                                    min: params.minDb,
                                    max: params.maxDb,
                                    divisions: ((params.maxDb - params.minDb) * 2).round().clamp(1, 120),
                                    semanticFormatterCallback: (v) => '${formatHz(params.centerHz[i])}: ${_db(v)}',
                                    onChanged: model.enabled ? (v) => model.setBandGain(i, v) : null,
                                  ),
                                ),
                              ),
                              Text(formatHz(params.centerHz[i]), style: TextStyle(fontSize: 12, color: muted)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      )),
    );
  }
}
