import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_filters.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Envuelve una lista de canciones con orden y filtros. Recuerda el último
/// orden elegido en cada pantalla ([screenKey]) y entrega al [builder] las
/// canciones visibles y la barra de controles para ponerla donde convenga.
class SongListFilter extends StatefulWidget {
  final String screenKey;
  final List<Song> songs;
  final bool showDownloaded;
  final bool showFavorites;

  /// Chip «Práctica coral»; solo se ve si la lista trae pistas Vox Estudio.
  final bool showChoral;

  /// Campo de filtro rápido por texto.
  final bool showText;
  final Widget Function(BuildContext context, List<Song> visible, Widget controls) builder;

  const SongListFilter({
    super.key,
    required this.screenKey,
    required this.songs,
    required this.builder,
    this.showDownloaded = true,
    this.showFavorites = true,
    this.showChoral = true,
    this.showText = false,
  });

  static String prefsKey(String screen) => 'kSongSort_$screen';

  @override
  State<SongListFilter> createState() => _SongListFilterState();
}

class _SongListFilterState extends State<SongListFilter> {
  SongSort _sort = SongSort.original;
  SongFilters _filters = const SongFilters();

  @override
  void initState() {
    super.initState();
    _loadSort();
  }

  Future<void> _loadSort() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final sort = SongSort.fromName(prefs.getString(SongListFilter.prefsKey(widget.screenKey)));
      if (mounted && sort != _sort) setState(() => _sort = sort);
    } catch (_) {}
  }

  Future<void> _setSort(SongSort sort) async {
    setState(() => _sort = sort);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(SongListFilter.prefsKey(widget.screenKey), sort.name);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final favs = context.watch<FavoriteModel>();
    final downloads = context.watch<DownloadModel>();
    final visible = applySongFilters(
      widget.songs,
      _sort,
      _filters,
      favorites: favs.isCollect,
      downloaded: downloads.isDownload,
    );
    final controls = SongListControls(
      sort: _sort,
      filters: _filters,
      onSort: _setSort,
      onFilters: (f) => setState(() => _filters = f),
      showDownloaded: widget.showDownloaded,
      showFavorites: widget.showFavorites,
      showChoral: widget.showChoral && widget.songs.any((s) => s.isChoralPractice),
      showText: widget.showText,
    );
    return widget.builder(context, visible, controls);
  }
}

/// Barra de orden (menú) y filtros (chips y texto opcional).
class SongListControls extends StatelessWidget {
  final SongSort sort;
  final SongFilters filters;
  final ValueChanged<SongSort> onSort;
  final ValueChanged<SongFilters> onFilters;
  final bool showDownloaded;
  final bool showFavorites;
  final bool showChoral;
  final bool showText;

  const SongListControls({
    super.key,
    required this.sort,
    required this.filters,
    required this.onSort,
    required this.onFilters,
    this.showDownloaded = true,
    this.showFavorites = true,
    this.showChoral = false,
    this.showText = false,
  });

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (showText)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Filtrar',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
              ),
              onChanged: (v) => onFilters(filters.copyWith(text: v.trim())),
            ),
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            PopupMenuButton<SongSort>(
              tooltip: 'Ordenar',
              initialValue: sort,
              onSelected: onSort,
              itemBuilder: (_) => [
                for (final s in SongSort.values)
                  CheckedPopupMenuItem(value: s, checked: s == sort, child: Text(s.label)),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.sort, size: 18, color: muted),
                  const SizedBox(width: 6),
                  Text(sort.label, style: TextStyle(fontSize: 13, color: muted)),
                ]),
              ),
            ),
            if (showDownloaded) ...[
              const SizedBox(width: 6),
              FilterChip(
                label: const Text('Descargadas'),
                selected: filters.downloaded,
                onSelected: (v) => onFilters(filters.copyWith(downloaded: v)),
              ),
            ],
            if (showFavorites) ...[
              const SizedBox(width: 6),
              FilterChip(
                label: const Text('Favoritas'),
                selected: filters.favorites,
                onSelected: (v) => onFilters(filters.copyWith(favorites: v)),
              ),
            ],
            if (showChoral) ...[
              const SizedBox(width: 6),
              FilterChip(
                label: const Text('Práctica coral'),
                selected: filters.choral,
                onSelected: (v) => onFilters(filters.copyWith(choral: v)),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}
