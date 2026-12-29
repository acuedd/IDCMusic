import 'package:church_of_christ/utils/downloads_flag.dart';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/empty_state.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/play_shuffle_row.dart';
import 'package:church_of_christ/ui/widgets/result_section.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/ui/widgets/song_list_controls.dart';
import 'package:church_of_christ/ui/widgets/starter_songs.dart';
import 'package:church_of_christ/ui/widgets/tab_switcher.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Pestaña Favoritas: mismo lenguaje que Biblioteca (encabezado, resumen,
/// Reproducir / Aleatorio, filtro local y estado vacío sobrio).
class FavoritePage extends StatefulWidget {
  const FavoritePage({super.key});

  @override
  State<FavoritePage> createState() => _FavoritePageState();
}

class _FavoritePageState extends State<FavoritePage> with AutomaticKeepAliveClientMixin {
  String _query = '';

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final all = context.watch<FavoriteModel>().favoriteSong;
    final muted = mutedOnAmbientOf(context);
    final q = Catalog.normalize(_query);
    final songs = q.isEmpty
        ? all
        : all
            .where(
                (s) => Catalog.normalize('${s.title ?? ''} ${s.author ?? ''} ${s.name_collection ?? ''}').contains(q))
            .toList();
    final dur = Catalog.durationOf(all);
    final summary = [
      '${all.length} ${all.length == 1 ? 'canción' : 'canciones'}',
      if (dur != null) Catalog.formatDuration(dur),
    ].join(' · ');

    return AmbientPage(
      child: SafeArea(
        bottom: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Text('Favoritas', style: GetTextStyle.XL(context)),
          ),
          if (all.isEmpty)
            const Expanded(
              child: SafeArea(
                top: false,
                child: EmptyState(
                  icon: Icons.favorite_border,
                  title: 'Aún no tienes favoritas',
                  message: 'Toca el corazón en cualquier canción para guardarla aquí',
                  action: ExploreCatalogButton(),
                  child: StarterSongs(),
                ),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
              child: Text(summary, style: GetTextStyle.S(context).copyWith(color: muted)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: GlassSurface(
                layer: GlassLayer.raised,
                blur: false,
                borderRadius: BorderRadius.circular(24),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Buscar en favoritas',
                    prefixIcon: Icon(Icons.search, size: 20),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: SongListFilter(
                screenKey: 'favorites',
                songs: songs,
                showFavorites: false,
                builder: (context, songs, controls) => Column(children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                    child: GlassSurface(
                      blur: false,
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Align(alignment: Alignment.centerLeft, heightFactor: 1, child: controls),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: PlayShuffleRow(
                      playLabel: 'Reproducir todo',
                      onPlay: songs.isEmpty ? null : () => SongListPage.play(context, songs),
                      icons: [
                        IconButton(
                          tooltip: 'Aleatorio',
                          icon: const Icon(Icons.shuffle, size: 22),
                          onPressed: songs.isEmpty ? null : () => SongListPage.play(context, songs, shuffle: true),
                        ),
                        if (kDownloadsEnabled) DownloadAllButton(songs: () async => songs),
                      ],
                    ),
                  ),
                  Expanded(
                    child: songs.isEmpty
                        ? SafeArea(
                            top: false,
                            child:
                                Center(child: Text('Sin coincidencias para "$_query"', style: TextStyle(color: muted))))
                        : ListPanel(
                            child: ListView.builder(
                            padding: EdgeInsets.only(top: 6, bottom: AmbientPage.bottomPadding(context)),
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
                                  child: const Icon(Icons.heart_broken_outlined, color: Colors.white),
                                ),
                                onDismissed: (_) {
                                  Haptics.medium();
                                  final favorites = context.read<FavoriteModel>();
                                  favorites.collect(song);
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(SnackBar(
                                      content: Text('Quitada de favoritas: ${song.title ?? ''}'),
                                      action:
                                          SnackBarAction(label: 'Deshacer', onPressed: () => favorites.collect(song)),
                                    ));
                                },
                                child: SongItem(song: song, songs: songs, index: i),
                              );
                            },
                          )),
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
