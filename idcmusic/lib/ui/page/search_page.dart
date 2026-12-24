import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/search_index.dart';
import 'package:church_of_christ/model/search_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Búsqueda global sobre el catálogo ya cargado (sin red): canciones,
/// artistas, álbumes y temas agrupados, filtrando mientras se escribe.
/// Tolera acentos y un error de escritura, puede buscar dentro de las letras
/// guardadas y recuerda las últimas búsquedas.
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

  List<String> _history = const [];
  bool _inLyrics = false;

  /// Texto plano de las letras guardadas, por songid (se lee una vez).
  Map<String, String>? _lyrics;

  @override
  void initState() {
    super.initState();
    SearchHistory.load().then((h) {
      if (mounted) setState(() => _history = h);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    // Lo último que se buscó queda en el historial aunque no se pulse Buscar.
    if (_query.trim().isNotEmpty) SearchHistory.add(_query).catchError((_) => const <String>[]);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _remember() async {
    if (_query.trim().isEmpty) return;
    final h = await SearchHistory.add(_query);
    if (mounted) setState(() => _history = h);
  }

  void _setQuery(String q) => setState(() {
        _controller.text = q;
        _controller.selection = TextSelection.collapsed(offset: q.length);
        _query = q;
      });

  Future<void> _toggleLyrics(bool on) async {
    setState(() => _inLyrics = on);
    if (!on || _lyrics != null) return;
    Map<String, String> raw;
    try {
      raw = await context.read<LyricsRepository>().cache.allTexts();
    } catch (_) {
      raw = await LyricsCache().allTexts().catchError((_) => <String, String>{});
    }
    final plain = {for (final e in raw.entries) e.key: lyricsAsPlainText(parseLyrics(e.value))};
    if (mounted) setState(() => _lyrics = plain);
  }

  /// Canciones cuya letra guardada coincide, con la línea que coincide.
  List<(Song, String)> _lyricHits(Catalog catalog, Set<String> exclude) {
    final lyrics = _lyrics;
    if (!_inLyrics || lyrics == null || lyrics.isEmpty) return const [];
    final byId = {for (final s in catalog.songs) '${s.songid}': s};
    final hits = <(Song, String)>[];
    for (final e in lyrics.entries) {
      final song = byId[e.key];
      if (song == null || exclude.contains(e.key)) continue;
      final line = lyricsLineMatch(_query, e.value);
      if (line != null) hits.add((song, line));
    }
    return hits;
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<HomeModel>().catalog;
    final songModel = context.watch<SongModel>();
    final muted = AppPalette.mutedOf(context);
    final q = normalize(_query);

    final titleSongs = q.isEmpty ? <Song>[] : searchSongs(_query, catalog.songs);
    final lyricHits =
        q.isEmpty ? const <(Song, String)>[] : _lyricHits(catalog, {for (final s in titleSongs) '${s.songid}'});
    final songs = [...titleSongs, for (final h in lyricHits) h.$1];
    final lyricLine = {for (final h in lyricHits) '${h.$1.songid}': h.$2};
    final artists =
        q.isEmpty ? <ArtistStats>[] : catalog.artistsWithSongs.where((a) => textMatches(_query, a.name)).toList();
    final albums = q.isEmpty
        ? <Collection>[]
        : catalog.collections
            .where((c) => textMatches(_query, c.name_collection ?? '') || textMatches(_query, c.fullname ?? ''))
            .toList();
    final themes = q.isEmpty ? <String>[] : catalog.themes(50).where((t) => textMatches(_query, t)).toList();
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
                  onSubmitted: (_) {
                    FocusScope.of(context).unfocus();
                    _remember();
                  },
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                avatar: const Icon(Icons.lyrics_outlined, size: 18),
                label: const Text('Buscar en letras'),
                tooltip: 'Incluye las letras guardadas en el teléfono',
                selected: _inLyrics,
                onSelected: _toggleLyrics,
              ),
            ),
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
                          if (songs.isNotEmpty) ...[
                            _header(context, 'Canciones', muted,
                                action: songs.length > _maxSongs
                                    ? TextButton(
                                        onPressed: () {
                                          _remember();
                                          SongListPage.open(context,
                                              title: 'Resultados', subtitle: '"$_query"', songs: songs);
                                        },
                                        child: Text('Ver las ${songs.length}'),
                                      )
                                    : null),
                            for (var i = 0; i < songs.length && i < _maxSongs; i++)
                              SongItem(
                                  song: songs[i],
                                  songs: songs,
                                  index: i,
                                  subtitle: lyricLine['${songs[i].songid}'] == null
                                      ? null
                                      : '«${lyricLine['${songs[i].songid}']}»'),
                          ],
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
                                    imageUrl: c.path_image,
                                    label: c.name_collection ?? '',
                                    seed: c.id,
                                    size: 44,
                                    radius: 8),
                                title:
                                    Text(c.name_collection ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text(c.fullname ?? '', style: TextStyle(fontSize: 12, color: muted)),
                                onTap: () => Navigator.push(context, SlideLeftRouteBuilder(AlbumsPage(c))),
                              ),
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
      if (_history.isNotEmpty) ...[
        _header(context, 'Búsquedas recientes', muted,
            padded: false,
            action: TextButton(
              onPressed: () async {
                await SearchHistory.clear();
                if (mounted) setState(() => _history = const []);
              },
              child: const Text('Borrar historial'),
            )),
        for (final h in _history)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Icon(Icons.history, color: muted),
            title: Text(h),
            onTap: () => _setQuery(h),
            trailing: IconButton(
              tooltip: 'Quitar del historial',
              icon: const Icon(Icons.close, size: 18),
              onPressed: () async {
                final next = await SearchHistory.remove(h);
                if (mounted) setState(() => _history = next);
              },
            ),
          ),
        const SizedBox(height: 16),
      ],
      Text(
          'Escribe para buscar en ${catalog.songs.length} canciones, '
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
