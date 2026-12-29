import 'dart:async';

import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/bottom_action_bar.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/note_picker.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Herramienta «Nota de referencia»: da cualquier nota sin elegir un canto.
class ReferenceNotePage extends StatefulWidget {
  const ReferenceNotePage({super.key});

  @override
  State<ReferenceNotePage> createState() => _ReferenceNotePageState();
}

class _ReferenceNotePageState extends State<ReferenceNotePage> {
  /// Se lee al empezar: en dispose ya no se puede consultar el árbol.
  late final TonePlayer _tones;
  int _note = 69;

  @override
  void initState() {
    super.initState();
    _tones = context.read<TonePlayer>();
  }

  @override
  void dispose() {
    unawaited(_tones.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hz = frequencyOf(_note).toStringAsFixed(1).replaceFirst('.', ',');
    return AmbientPage(
      child: Column(children: [
        const GlassTitleBar(title: 'Nota de referencia'),
        Expanded(
          child: ActionBarBody(
            bar: BottomActionBar(
              primary: FilledButton.icon(
                onPressed: () => unawaited(_tones.playNotes([_note])),
                icon: const Icon(Icons.volume_up_rounded),
                label: const Text('Escuchar'),
              ),
            ),
            child: Builder(
              builder: (context) => ListView(
                padding: EdgeInsets.fromLTRB(16, 8, 16, AmbientPage.bottomPadding(context)),
                children: [
                  GlassSurface(
                    layer: GlassLayer.raised,
                    blur: false,
                    borderRadius: BorderRadius.circular(26),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
                    child: Semantics(
                      liveRegion: true,
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(
                              text: noteName(_note),
                              style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800)),
                          TextSpan(
                              text: ' · $hz Hz',
                              style: TextStyle(fontSize: 18, color: AppPalette.mutedOf(context))),
                        ]),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  GlassSurface(
                    blur: false,
                    borderRadius: BorderRadius.circular(26),
                    padding: const EdgeInsets.all(16),
                    child: NotePicker(value: _note, onChanged: (note) => setState(() => _note = note)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
