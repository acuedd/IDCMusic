import 'dart:async';
import 'dart:math' as math;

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
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/result_section.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Fila de resultados: el modelo ligero del que sale cada widget.
sealed class _Row {
  const _Row();
}

class _Song extends _Row {
  final int index;
  const _Song(this.index);
}

/// Una sola fila con todos los chips de temas (es un `Wrap` corto).
class _Themes extends _Row {
  final List<String> themes;
  const _Themes(this.themes);
}

class _Artist extends _Row {
  final ArtistStats artist;
  const _Artist(this.artist);
}

class _Album extends _Row {
  final Collection album;
  const _Album(this.album);
}

/// Tramo de una sección, la unidad que `ListView.builder` materializa solo
/// para lo visible. Una sección larga (150 artistas) son varios tramos.
class _Block {
  static const _maxRows = 20;

  final String title;
  final List<_Row> rows;

  /// Añade «Ver las N» a las canciones.
  final bool seeAll;
  final bool first;
  final bool last;
  const _Block(this.title, this.rows, {this.seeAll = false, required this.first, required this.last});

  static List<_Block> split(String title, List<_Row> rows, {bool seeAll = false}) => [
        for (var i = 0; i < rows.length; i += _maxRows)
          _Block(title, rows.sublist(i, math.min(i + _maxRows, rows.length)),
              seeAll: seeAll, first: i == 0, last: i + _maxRows >= rows.length),
      ];
}

/// Búsqueda global sobre el catálogo ya cargado (sin red): canciones,
/// artistas, álbumes y temas agrupados, filtrando mientras se escribe.
/// Tolera acentos y un error de escritura, puede buscar dentro de las letras
/// guardadas y recuerda las últimas búsquedas.
class SearchPage extends StatefulWidget {
  final String input;
  const SearchPage({super.key, this.input = ''});

  /// Pausa tras la última tecla antes de filtrar el catálogo.
  static const Duration debounce = Duration(milliseconds: 250);

  /// Avisa cada vez que se filtra el catálogo, para probar cuántas veces ocurre.
  @visibleForTesting
  static void Function()? debugOnSearch;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

/// Resultados de una consulta, calculados una vez y reutilizados mientras no
/// cambien la consulta, el catálogo ni las letras.
class _Results {
  final List<Song> songs;
  final Map<String, String> lyricLine;
  final List<_Block> blocks;
  final bool empty;
  const _Results({required this.songs, required this.lyricLine, required this.blocks, required this.empty});
}

class _SearchPageState extends State<SearchPage> {
  late final TextEditingController _controller = TextEditingController(text: widget.input);
  late String _query = widget.input;
  Timer? _debounce;

  // Memoria del último filtrado (ver _results).
  _Results? _memo;
  String? _memoQuery;
  Catalog? _memoCatalog;
  bool? _memoInLyrics;
  Map<String, String>? _memoLyrics;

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
    _debounce?.cancel();
    // Lo último que se buscó queda en el historial aunque no se pulse Buscar
    // (lo escrito, aunque la pausa del filtrado no haya vencido).
    final last = _controller.text;
    if (last.trim().isNotEmpty) SearchHistory.add(last).catchError((_) => const <String>[]);
    _controller.dispose();
    super.dispose();
  }

  /// Teclear no filtra en cada pulsación: se espera [SearchPage.debounce]
  /// desde la última tecla. Borrar sí aplica al instante.
  void _onChanged(String v) {
    _debounce?.cancel();
    if (v.isEmpty) {
      setState(() => _query = v);
      return;
    }
    _debounce = Timer(SearchPage.debounce, () {
      if (mounted) setState(() => _query = v);
    });
  }

  Future<void> _remember() async {
    if (_query.trim().isEmpty) return;
    final h = await SearchHistory.add(_query);
    if (mounted) setState(() => _history = h);
  }

  void _setQuery(String q) => setState(() {
        _debounce?.cancel();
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
  List<(Song, String)> _lyricHits(Catalog catalog, SearchQuery query, Set<String> exclude) {
    final lyrics = _lyrics;
    if (!_inLyrics || lyrics == null || lyrics.isEmpty) return const [];
    final byId = {for (final s in catalog.songs) '${s.songid}': s};
    final hits = <(Song, String)>[];
    for (final e in lyrics.entries) {
      final song = byId[e.key];
      if (song == null || exclude.contains(e.key)) continue;
      final line = query.lyricsLine(e.value);
      if (line != null) hits.add((song, line));
    }
    return hits;
  }

  /// Filtra el catálogo solo si cambió algo desde la última vez: un redibujado
  /// ajeno (reproducción, favoritos) reutiliza los resultados.
  _Results _results(Catalog catalog) {
    final memo = _memo;
    if (memo != null &&
        _memoQuery == _query &&
        identical(_memoCatalog, catalog) &&
        _memoInLyrics == _inLyrics &&
        identical(_memoLyrics, _lyrics)) {
      return memo;
    }
    final r = _compute(catalog);
    _memo = r;
    _memoQuery = _query;
    _memoCatalog = catalog;
    _memoInLyrics = _inLyrics;
    _memoLyrics = _lyrics;
    return r;
  }

  _Results _compute(Catalog catalog) {
    SearchPage.debugOnSearch?.call();
    // La consulta se normaliza una vez para todo el catálogo.
    final query = SearchQuery(_query);
    final q = query.text;
    final titleSongs = q.isEmpty ? <Song>[] : query.songs(catalog.songs);
    final lyricHits =
        q.isEmpty ? const <(Song, String)>[] : _lyricHits(catalog, query, {for (final s in titleSongs) '${s.songid}'});
    final songs = [...titleSongs, for (final h in lyricHits) h.$1];
    final lyricLine = {for (final h in lyricHits) '${h.$1.songid}': h.$2};
    final artists =
        q.isEmpty ? <ArtistStats>[] : catalog.artistsWithSongs.where((a) => query.matchesText(a.name)).toList();
    final albums = q.isEmpty
        ? <Collection>[]
        : catalog.collections
            .where((c) => query.matchesText(c.name_collection ?? '') || query.matchesText(c.fullname ?? ''))
            .toList();
    final themes = q.isEmpty ? <String>[] : catalog.themes(50).where(query.matchesText).toList();
    final empty = q.isNotEmpty && songs.isEmpty && artists.isEmpty && albums.isEmpty && themes.isEmpty;
    final blocks = [
      ..._Block.split('Canciones', [for (var i = 0; i < songs.length && i < _maxSongs; i++) _Song(i)],
          seeAll: songs.length > _maxSongs),
      ..._Block.split('Temas', [if (themes.isNotEmpty) _Themes(themes)]),
      ..._Block.split('Artistas', [for (final a in artists) _Artist(a)]),
      ..._Block.split('Álbumes', [for (final c in albums) _Album(c)]),
    ];
    return _Results(songs: songs, lyricLine: lyricLine, blocks: blocks, empty: empty);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<HomeModel>().catalog;
    return AmbientPage(
      child: SafeArea(
        bottom: false,
        child: Column(children: [
          _searchBar(context),
          _lyricsChip(context),
          // Con el contexto de dentro de la página, que conoce el margen del
          // mini reproductor.
          Expanded(child: Builder(builder: (context) => _body(context, catalog))),
        ]),
      ),
    );
  }

  Widget _searchBar(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
        child: Row(children: [
          IconButton(
            tooltip: 'Atrás',
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context),
          ),
          Expanded(
            child: GlassSurface(
              layer: GlassLayer.raised,
              borderRadius: BorderRadius.circular(24),
              child: TextField(
                controller: _controller,
                autofocus: widget.input.isEmpty,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) {
                  FocusScope.of(context).unfocus();
                  _remember();
                },
                onChanged: _onChanged,
                decoration: InputDecoration(
                  hintText: 'Buscar canción, artista, álbum o tema',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Borrar búsqueda',
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _controller.clear();
                            _onChanged('');
                          },
                        ),
                ),
              ),
            ),
          ),
        ]),
      );

  Widget _lyricsChip(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FilterChip(
            avatar: const Icon(Icons.lyrics_outlined, size: 18),
            label: const Text('Buscar en letras'),
            tooltip: 'Incluye las letras guardadas en el teléfono',
            selected: _inLyrics,
            side: _inLyrics ? BorderSide(color: Theme.of(context).colorScheme.secondary, width: 1.5) : null,
            onSelected: _toggleLyrics,
          ),
        ),
      );

  Widget _body(BuildContext context, Catalog catalog) {
    if (normalize(_query).isEmpty) return _hint(context, catalog);
    final results = _results(catalog);
    if (results.empty) {
      final color = mutedOnAmbientOf(context);
      return Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 0, 24, AmbientPage.bottomPadding(context)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.search_off, size: 48, color: color),
            const SizedBox(height: 12),
            Text('Sin resultados para "$_query"', textAlign: TextAlign.center, style: TextStyle(color: color)),
          ]),
        ),
      );
    }
    final muted = AppPalette.mutedOf(context);
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(bottom: AmbientPage.bottomPadding(context)),
      itemCount: results.blocks.length,
      itemBuilder: (context, i) {
        final block = results.blocks[i];
        final rows = [for (final row in block.rows) _row(context, row, catalog, results, muted)];
        if (!block.first) return ResultPanel(first: false, last: block.last, children: rows);
        return ResultSection(
          title: block.title,
          continues: !block.last,
          trailing: block.seeAll
              ? TextButton(
                  onPressed: () {
                    _remember();
                    SongListPage.open(context, title: 'Resultados', subtitle: '"$_query"', songs: results.songs);
                  },
                  child: Text('Ver las ${results.songs.length}'),
                )
              : null,
          children: rows,
        );
      },
    );
  }

  Widget _row(BuildContext context, _Row row, Catalog catalog, _Results results, Color muted) {
    switch (row) {
      case _Song(:final index):
        final song = results.songs[index];
        final line = results.lyricLine['${song.songid}'];
        return SongItem(song: song, songs: results.songs, index: index, subtitle: line == null ? null : '«$line»');
      case _Themes(:final themes):
        return _themeChips(context, catalog, themes);
      case _Artist(artist: final a):
        return ListTile(
          leading: CoverArt(imageUrl: a.image, label: a.name, seed: a.id, size: 44, circle: true),
          title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${a.songs.length} ${a.songs.length == 1 ? 'canción' : 'canciones'}',
              style: TextStyle(fontSize: 12, color: muted)),
          onTap: () => ArtistDetailPage.open(context, a.name),
        );
      case _Album(album: final c):
        return ListTile(
          leading: CoverArt(imageUrl: c.path_image, label: c.name_collection ?? '', seed: c.id, size: 44, radius: 8),
          title: Text(c.name_collection ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(c.fullname ?? '', style: TextStyle(fontSize: 12, color: muted)),
          onTap: () => Navigator.push(context, SlideLeftRouteBuilder(AlbumsPage(c))),
        );
    }
  }

  Widget _themeChips(BuildContext context, Catalog catalog, List<String> themes) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Wrap(spacing: 8, children: [
          for (final t in themes)
            ActionChip(
              label: Text(t),
              onPressed: () => SongListPage.open(context, title: t, subtitle: 'Tema', songs: catalog.songsWithTag(t)),
            ),
        ]),
      );

  Widget _hint(BuildContext context, Catalog catalog) {
    final muted = AppPalette.mutedOf(context);
    final themes = catalog.themes(8);
    return ListView(padding: EdgeInsets.only(bottom: AmbientPage.bottomPadding(context)), children: [
      if (_history.isNotEmpty)
        ResultSection(
          title: 'Búsquedas recientes',
          trailing: TextButton(
            onPressed: () async {
              await SearchHistory.clear();
              if (mounted) setState(() => _history = const []);
            },
            child: const Text('Borrar historial'),
          ),
          children: [
            for (final h in _history)
              ListTile(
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
          ],
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Text(
            'Escribe para buscar en ${catalog.songs.length} canciones, '
            '${catalog.artistsWithSongs.length} artistas y ${catalog.collections.length} álbumes.',
            style: TextStyle(color: mutedOnAmbientOf(context))),
      ),
      if (themes.isNotEmpty) ResultSection(title: 'Temas', children: [_themeChips(context, catalog, themes)]),
    ]);
  }
}
