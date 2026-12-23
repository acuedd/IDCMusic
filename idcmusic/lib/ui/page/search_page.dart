import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Búsqueda global sobre el catálogo ya cargado (sin red): canciones,
/// artistas, álbumes y temas agrupados, filtrando mientras se escribe.
class SearchPage extends StatefulWidget {
  final String input;
  const SearchPage({super.key, this.input = ''});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final TextEditingController _controller = TextEditingController(text: widget.input);
  late String _query = widget.input;

  static const _maxSongs = 8;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<HomeModel>().catalog;
    final songModel = context.watch<SongModel>();
    final muted = AppPalette.mutedOf(context);
    final q = Catalog.normalize(_query);

    final songs = q.isEmpty ? <Song>[] : catalog.search(_query);
    final artists = q.isEmpty
        ? <ArtistStats>[]
        : catalog.artistsWithSongs.where((a) => Catalog.normalize(a.name).contains(q)).toList();
    final albums = q.isEmpty
        ? <Collection>[]
        : catalog.collections
            .where((c) =>
                Catalog.normalize(c.name_collection ?? '').contains(q) ||
                Catalog.normalize(c.fullname ?? '').contains(q))
            .toList();
    final themes = q.isEmpty
        ? <String>[]
        : catalog.themes(50).where((t) => Catalog.normalize(t).contains(q)).toList();
    final empty = q.isNotEmpty && songs.isEmpty && artists.isEmpty && albums.isEmpty && themes.isEmpty;

    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
            child: Row(children: [
              IconButton(
                tooltip: 'Atrás',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.pop(context),
              ),
              Expanded(
                child: TextField(
                  controller: _controller,
                  autofocus: widget.input.isEmpty,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => FocusScope.of(context).unfocus(),
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Buscar canción, artista, álbum o tema',
                    filled: true,
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Borrar búsqueda',
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(() {
                              _controller.clear();
                              _query = '';
                            }),
                          ),
                  ),
                ),
              ),
            ]),
          ),
          Expanded(
            child: q.isEmpty
                ? _hint(context, catalog, muted)
                : empty
                    ? Center(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.search_off, size: 48, color: muted),
                          const SizedBox(height: 12),
                          Text('Sin resultados para "$_query"', style: TextStyle(color: muted)),
                        ]),
                      )
                    : ListView(
                        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.only(bottom: 24),
                        children: [
                          if (themes.isNotEmpty) ...[
                            _header(context, 'Temas', muted),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Wrap(spacing: 8, children: [
                                for (final t in themes)
                                  ActionChip(
                                    label: Text(t),
                                    onPressed: () => SongListPage.open(context,
                                        title: t, subtitle: 'Tema', songs: catalog.songsWithTag(t)),
                                  ),
                              ]),
                            ),
                          ],
                          if (artists.isNotEmpty) ...[
                            _header(context, 'Artistas', muted),
                            for (final a in artists)
                              ListTile(
                                leading: CoverArt(imageUrl: a.image, label: a.name, seed: a.id, size: 44, circle: true),
                                title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text('${a.songs.length} ${a.songs.length == 1 ? 'canción' : 'canciones'}',
                                    style: TextStyle(fontSize: 12, color: muted)),
                                onTap: () => ArtistDetailPage.open(context, a.name),
                              ),
                          ],
                          if (albums.isNotEmpty) ...[
                            _header(context, 'Álbumes', muted),
                            for (final c in albums)
                              ListTile(
                                leading: CoverArt(
                                    imageUrl: c.path_image, label: c.name_collection ?? '', seed: c.id, size: 44, radius: 8),
                                title: Text(c.name_collection ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text(c.fullname ?? '', style: TextStyle(fontSize: 12, color: muted)),
                                onTap: () => Navigator.push(context, SlideLeftRouteBuilder(AlbumsPage(c))),
                              ),
                          ],
                          if (songs.isNotEmpty) ...[
                            _header(context, 'Canciones', muted,
                                action: songs.length > _maxSongs
                                    ? TextButton(
                                        onPressed: () => SongListPage.open(context,
                                            title: 'Resultados', subtitle: '"$_query"', songs: songs),
                                        child: Text('Ver las ${songs.length}'),
                                      )
                                    : null),
                            for (var i = 0; i < songs.length && i < _maxSongs; i++)
                              SongItem(song: songs[i], songs: songs, index: i),
                          ],
                        ],
                      ),
          ),
        ]),
      ),
      bottomNavigationBar: songModel.currentSongOrNull == null
          ? null
          : BottomAppBar(padding: EdgeInsets.zero, child: PlayerWidget(songModel)),
    );
  }

  Widget _hint(BuildContext context, Catalog catalog, Color muted) {
    final themes = catalog.themes(8);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Escribe para buscar en ${catalog.songs.length} canciones, '
          '${catalog.artistsWithSongs.length} artistas y ${catalog.collections.length} álbumes.',
          style: TextStyle(color: muted)),
      if (themes.isNotEmpty) ...[
        const SizedBox(height: 20),
        _header(context, 'Temas', muted, padded: false),
        Wrap(spacing: 8, children: [
          for (final t in themes)
            ActionChip(
              label: Text(t),
              onPressed: () => SongListPage.open(context, title: t, subtitle: 'Tema', songs: catalog.songsWithTag(t)),
            ),
        ]),
      ],
    ]);
  }

  Widget _header(BuildContext context, String text, Color muted, {Widget? action, bool padded = true}) => Padding(
        padding: padded ? const EdgeInsets.fromLTRB(16, 18, 8, 4) : const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(
            child: Text(text.toUpperCase(),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1, color: muted)),
          ),
          if (action != null) action,
        ]),
      );
}
