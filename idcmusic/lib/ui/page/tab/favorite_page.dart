import 'dart:io';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/ui/widgets/song_list_controls.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Pestaña Favoritas: mismo lenguaje que Biblioteca (encabezado, resumen,
/// Reproducir / Aleatorio, filtro local y estado vacío sobrio).
class FavoritePage extends StatefulWidget {
  const FavoritePage({super.key});

  @override
  State<FavoritePage> createState() => _FavoritePageState();
}

class _FavoritePageState extends State<FavoritePage>
    with AutomaticKeepAliveClientMixin {
  String _query = '';

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final songModel = context.watch<SongModel>();
    final all = context.watch<FavoriteModel>().favoriteSong;
    final muted = AppPalette.mutedOf(context);
    final q = Catalog.normalize(_query);
    final songs = q.isEmpty
        ? all
        : all
            .where((s) => Catalog.normalize(
                    '${s.title ?? ''} ${s.author ?? ''} ${s.name_collection ?? ''}')
                .contains(q))
            .toList();
    final dur = Catalog.durationOf(all);
    final summary = [
      '${all.length} ${all.length == 1 ? 'canción' : 'canciones'}',
      if (dur != null) Catalog.formatDuration(dur),
    ].join(' · ');

    return Scaffold(
      bottomNavigationBar: songModel.hasSongs
          ? BottomAppBar(child: PlayerWidget(songModel))
          : null,
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Text('Favoritas', style: GetTextStyle.XL(context)),
          ),
          if (all.isEmpty)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.favorite_border, size: 48, color: muted),
                    const SizedBox(height: 12),
                    Text('No tienes favoritas', style: GetTextStyle.L(context)),
                    const SizedBox(height: 6),
                    Text(
                        'Toca el corazón en cualquier canción para guardarla aquí',
                        textAlign: TextAlign.center,
                        style: GetTextStyle.S(context)),
                  ]),
                ),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
              child: Text(summary, style: GetTextStyle.S(context)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Buscar en favoritas',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  isDense: true,
                  filled: true,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none),
                ),
              ),
            ),
            Expanded(
              child: SongListFilter(
                screenKey: 'favorites',
                songs: songs,
                showFavorites: false,
                builder: (context, songs, controls) => Column(children: [
                  controls,
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: songs.isEmpty
                              ? null
                              : () => SongListPage.play(context, songs),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Reproducir'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: songs.isEmpty
                              ? null
                              : () => SongListPage.play(context, songs,
                                  shuffle: true),
                          icon: const Icon(Icons.shuffle),
                          label: const Text('Aleatorio'),
                        ),
                      ),
                      if (!Platform.isIOS) ...[
                        const SizedBox(width: 12),
                        DownloadAllButton(
                            songs: () async => songs, outlined: true),
                      ],
                    ]),
                  ),
                  Expanded(
                    child: songs.isEmpty
                        ? Center(
                            child: Text('Sin coincidencias para "$_query"',
                                style: TextStyle(color: muted)))
                        : ListView.builder(
                            padding: const EdgeInsets.only(bottom: 24),
                            itemCount: songs.length,
                            itemBuilder: (context, i) {
                              final song = songs[i];
                              return Dismissible(
                                key: ValueKey('fav-${song.songid}'),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 24),
                                  color: Colors.redAccent.withAlpha(140),
                                  child: const Icon(Icons.heart_broken_outlined,
                                      color: Colors.white),
                                ),
                                onDismissed: (_) {
                                  Haptics.medium();
                                  final favorites =
                                      context.read<FavoriteModel>();
                                  favorites.collect(song);
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(SnackBar(
                                      content: Text(
                                          'Quitada de favoritas: ${song.title ?? ''}'),
                                      action: SnackBarAction(
                                          label: 'Deshacer',
                                          onPressed: () =>
                                              favorites.collect(song)),
                                    ));
                                },
                                child: SongItem(
                                    song: song, songs: songs, index: i),
                              );
                            },
                          ),
                  ),
                ]),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}
