import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// «Empieza por estas»: canciones con su corazón para marcar la primera
/// favorita. Salen de lo escuchado o del catálogo guardado; nunca de la red.
class StarterSongs extends StatelessWidget {
  const StarterSongs({super.key});

  static const minSongs = 3;
  static const maxSongs = 5;

  /// Lo último escuchado; si no llega a [minSongs], se completa con la
  /// selección del día. Sin historial, solo la selección del día.
  static List<Song> pick(HistoryModel history, HomeModel home) {
    final byId = <String, Song>{};
    void fill(List<Song> from, int limit) {
      for (final s in from) {
        if (byId.length >= limit) return;
        byId.putIfAbsent('${s.songid}', () => s);
      }
    }

    fill(history.recent, maxSongs);
    if (byId.length < minSongs && home.hasData) {
      fill(home.catalog.discover(n: maxSongs), byId.isEmpty ? maxSongs : minSongs);
    }
    return byId.values.toList();
  }

  @override
  Widget build(BuildContext context) {
    final songs = pick(context.watch<HistoryModel>(), context.watch<HomeModel>());
    if (songs.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
        child: Text('EMPIEZA POR ESTAS',
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1, color: AppPalette.mutedOf(context))),
      ),
      for (final (i, s) in songs.indexed) SongItem(key: ValueKey('starter-${s.songid}'), song: s, songs: songs, index: i),
    ]);
  }
}
