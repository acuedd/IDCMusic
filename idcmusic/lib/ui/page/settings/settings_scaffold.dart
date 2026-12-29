import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Marco común de las páginas de Ajustes: barra con el título, los grupos en
/// una lista y el mini reproductor abajo cuando hay música, como en la portada.
class SettingsScaffold extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const SettingsScaffold({super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final hasSongs = context.select<SongModel, bool>((m) => m.hasSongs);
    return Scaffold(
      bottomNavigationBar: hasSongs ? BottomAppBar(child: PlayerWidget(context.read<SongModel>())) : null,
      body: AmbientBackground(
        child: ReadableWidth(child: Column(children: [
          GlassTitleBar(title: title),
          Expanded(
            child: SafeArea(
              top: false,
              child: ListView(padding: const EdgeInsets.only(bottom: 24), children: children),
            ),
          ),
        ])),
      ),
    );
  }
}
