import 'package:church_of_christ/utils/downloads_flag.dart';
import 'package:church_of_christ/utils/adaptive.dart';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/empty_state.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/play_shuffle_row.dart';
import 'package:church_of_christ/ui/widgets/result_section.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/ui/widgets/tab_switcher.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

export 'package:church_of_christ/ui/page/library/local_tab.dart';

part 'downloads_tab.dart';

Widget _chips<T>(List<(T, String)> options, T value, ValueChanged<T> onChanged) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: SizedBox(
        width: double.infinity,
        child: GlassSurface(
          blur: false,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Wrap(spacing: 8, children: [
            for (final o in options)
              ChoiceChip(label: Text(o.$2), selected: o.$1 == value, onSelected: (_) => onChanged(o.$1)),
          ]),
        ),
      ),
    );

Widget _search(String hint, ValueChanged<String> onChanged) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: GlassSurface(
        layer: GlassLayer.raised,
        blur: false,
        borderRadius: BorderRadius.circular(24),
        child: TextField(
          onChanged: onChanged,
          // Al tocar fuera el campo suelta el foco: si lo retuviera, cualquier
          // diálogo que se cierre después se lo devolvería y reabriría el teclado.
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: const Icon(Icons.search),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
        ),
      ),
    );

/// Encabezado de un grupo. [color] es el del texto cuando va directamente
/// sobre el fondo y no en un panel.
Widget _header(BuildContext context, String text, {Color? color}) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Text(
        text.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
            fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1, color: color ?? AppPalette.mutedOf(context)),
      ),
    );

String _plural(int n, String one, String many) => '$n ${n == 1 ? one : many}';

/// Fila de una lista con secciones: el modelo ligero que `ListView.builder`
/// materializa solo para lo visible.
/// Cada pestaña lo tipa con su elemento ([T]), así el `switch` solo tiene
/// las variantes que de verdad pinta.
sealed class _Row<T> {
  const _Row();
}

class _Header<T> extends _Row<T> {
  final String text;
  const _Header(this.text);
}

class _Item<T> extends _Row<T> {
  final T value;
  final int index;
  const _Item(this.value, this.index);
}

/// Alto de una línea de `Text` con [style] (sobre el estilo heredado, como lo
/// pinta el widget) y la escala de texto del sistema.
double _lineHeight(BuildContext context, TextStyle? style) => (TextPainter(
      text: TextSpan(text: 'Ág', style: DefaultTextStyle.of(context).style.merge(style)),
      maxLines: 1,
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout())
        .height;

// ---------------------------------------------------------------- Álbumes

class AlbumsTab extends StatefulWidget {
  final Catalog catalog;

  /// Qué hacer al tocar un álbum; sin él se abre a pantalla completa.
  final void Function(Collection album)? onOpen;

  /// Álbum abierto al lado de la rejilla: se resalta.
  final Collection? selected;
  const AlbumsTab({super.key, required this.catalog, this.onOpen, this.selected});

  @override
  State<AlbumsTab> createState() => _AlbumsTabState();
}

class _AlbumsTabState extends State<AlbumsTab> with AutomaticKeepAliveClientMixin {
  CollectionSort _sort = CollectionSort.recent;

  @override
  bool get wantKeepAlive => true;

  void _open(Collection c) {
    final onOpen = widget.onOpen;
    if (onOpen != null) return onOpen(c);
    Navigator.push(context, MaterialPageRoute(builder: (_) => AlbumsPage(c)));
  }

  /// [muted]: el texto secundario va directamente sobre el fondo. [background]:
  /// el color de fondo del estilo, para el velo de los álbumes vacíos.
  Widget _card(BuildContext context, Collection c, double w,
      {required Color muted, required Color background, bool empty = false}) {
    final cat = widget.catalog;
    final songs = cat.songsOfCollection(c);
    final dur = Catalog.durationOf(songs);
    final info = [
      _plural(songs.length, 'canción', 'canciones'),
      if (dur != null) Catalog.formatDuration(dur),
    ].join(' · ');
    final secondary = GetTextStyle.S(context).copyWith(color: muted);
    final accent = AppPalette.accentOnOf(context);
    // Por id: al refrescar el catálogo los álbumes son objetos nuevos.
    final selected = widget.selected != null && widget.selected!.id == c.id;
    final card = InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _open(c),
      child: SizedBox(
        width: w,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            CoverArt(imageUrl: c.path_image, label: c.name_collection ?? '', seed: c.id, size: w, radius: 16),
            // Un álbum vacío se atenúa con un velo del color de fondo: un
            // Opacity por tarjeta obligaba a una capa extra en cada repintado.
            if (empty)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: background.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            if (selected)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: accent, width: 3),
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 6),
          Text(c.name_collection ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GetTextStyle.M(context).copyWith(color: selected ? accent : (empty ? muted : null))),
          Text(c.fullname ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: secondary),
          Text(empty ? 'SIN CANCIONES' : info, maxLines: 1, overflow: TextOverflow.ellipsis, style: secondary),
        ]),
      ),
    );
    return widget.onOpen == null ? card : Semantics(selected: selected, child: card);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cat = widget.catalog;
    final muted = mutedOnAmbientOf(context);
    final background = isGlass(context)
        ? (AppPalette.isDark(context) ? glassBgDark : glassBgLight)
        : Theme.of(context).scaffoldBackgroundColor;
    final sorted = cat.collectionsSorted(_sort);
    final full = sorted.where((c) => cat.songsOfCollection(c).isNotEmpty).toList();
    final empty = sorted.where((c) => cat.songsOfCollection(c).isEmpty).toList();

    // Secciones (encabezado, álbumes) según el orden.
    final sections = <(String?, List<Collection>)>[];
    if (_sort == CollectionSort.alpha) {
      sections.add((null, full));
    } else {
      final groups = <String, List<Collection>>{};
      for (final c in full) {
        final key = _sort == CollectionSort.recent
            ? (cat.yearOf(c)?.toString() ?? 'Sin fecha')
            : ((c.fullname ?? '').trim().isEmpty ? Catalog.unknownArtist : c.fullname!.trim());
        groups.putIfAbsent(key, () => []).add(c);
      }
      final keys = groups.keys.toList();
      if (_sort == CollectionSort.recent && keys.remove('Sin fecha')) keys.add('Sin fecha');
      for (final k in keys) {
        sections.add((k, groups[k]!));
      }
    }
    if (empty.isNotEmpty) sections.add((full.isEmpty ? null : 'Sin canciones', empty));

    return LayoutBuilder(builder: (context, box) {
      const pad = 16.0, gap = 12.0;
      final columns = gridColumns(box.maxWidth);
      final w = (box.maxWidth - pad * 2 - gap * (columns - 1)) / columns;
      // Alto de la tarjeta: portada + separación + nombre + artista + detalle;
      // con él la celda de la rejilla mide lo mismo que la tarjeta del Wrap.
      final h =
          w + 6 + _lineHeight(context, GetTextStyle.M(context)) + 2 * _lineHeight(context, GetTextStyle.S(context));
      return CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _chips<CollectionSort>(const [
              (CollectionSort.recent, 'Recientes'),
              (CollectionSort.alpha, 'A–Z'),
              (CollectionSort.artist, 'Por artista'),
            ], _sort, (v) => setState(() => _sort = v)),
          ),
        ),
        for (final s in sections) ...[
          if (s.$1 != null) SliverToBoxAdapter(child: _header(context, s.$1!, color: muted)),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: pad, vertical: 4),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 16,
                crossAxisSpacing: gap,
                // +4 px de holgura: con fuentes reales la métrica de línea
                // puede redondear por encima de la medida y desbordar.
                childAspectRatio: w / (h + 4).ceilToDouble(),
              ),
              delegate: SliverChildBuilderDelegate(
                (context, i) => _card(context, s.$2[i], w,
                    muted: muted, background: background, empty: cat.songsOfCollection(s.$2[i]).isEmpty),
                childCount: s.$2.length,
              ),
            ),
          ),
        ],
        SliverToBoxAdapter(child: SizedBox(height: AmbientPage.bottomPadding(context))),
      ]);
    });
  }
}

// --------------------------------------------------------------- Artistas

class ArtistsTab extends StatefulWidget {
  final Catalog catalog;

  /// Qué hacer al tocar un artista; sin él se abre a pantalla completa.
  final void Function(String name)? onOpen;

  /// Artista abierto al lado de la lista: se resalta.
  final String? selectedName;
  const ArtistsTab({super.key, required this.catalog, this.onOpen, this.selectedName});

  @override
  State<ArtistsTab> createState() => _ArtistsTabState();
}

class _ArtistsTabState extends State<ArtistsTab> with AutomaticKeepAliveClientMixin {
  ArtistSort _sort = ArtistSort.alpha;
  String _query = '';

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final q = Catalog.normalize(_query);
    final list =
        widget.catalog.artistsSorted(_sort).where((a) => q.isEmpty || Catalog.normalize(a.name).contains(q)).toList();
    String? last;
    final rows = <_Row<ArtistStats>>[];
    for (final a in list) {
      if (_sort == ArtistSort.alpha) {
        final l = a.name == Catalog.unknownArtist ? '' : Catalog.letterOf(a.name);
        if (l != last) {
          last = l;
          if (l.isNotEmpty) rows.add(_Header(l));
        }
      }
      rows.add(_Item(a, rows.length));
    }
    return Column(children: [
      _search('Filtrar artistas', (v) => setState(() => _query = v)),
      _chips<ArtistSort>(const [(ArtistSort.alpha, 'A–Z'), (ArtistSort.mostSongs, 'Más canciones')], _sort,
          (v) => setState(() => _sort = v)),
      Expanded(
        child: ListPanel(
          child: ListView.builder(
            padding: EdgeInsets.only(bottom: AmbientPage.bottomPadding(context)),
            itemCount: rows.length,
            itemBuilder: (context, i) => switch (rows[i]) {
              _Header(:final text) => _header(context, text),
              _Item(:final value) => _artistTile(context, value),
            },
          ),
        ),
      ),
    ]);
  }

  Widget _artistTile(BuildContext context, ArtistStats a) {
    final sub = [
      _plural(a.songs.length, 'canción', 'canciones'),
      _plural(a.albums.length, 'álbum', 'álbumes'),
      if (a.appearsIn.isNotEmpty) 'aparece en ${a.appearsIn.length}',
    ].join(' · ');
    final accent = AppPalette.accentOnOf(context);
    return ListTile(
      selected: a.name == widget.selectedName,
      selectedColor: accent,
      selectedTileColor: accent.withValues(alpha: 0.12),
      leading: CoverArt(circle: true, size: 52, imageUrl: a.image, label: a.name, seed: a.id),
      title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => widget.onOpen != null ? widget.onOpen!(a.name) : ArtistDetailPage.open(context, a.name),
    );
  }
}

// -------------------------------------------------------------- Canciones

class SongsTab extends StatefulWidget {
  final Catalog catalog;
  const SongsTab({super.key, required this.catalog});

  @override
  State<SongsTab> createState() => _SongsTabState();
}

class _SongsTabState extends State<SongsTab> with AutomaticKeepAliveClientMixin {
  String _query = '';

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final songs = _query.trim().isEmpty ? widget.catalog.songs : widget.catalog.search(_query);
    return Column(children: [
      _search('Buscar canciones', (v) => setState(() => _query = v)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: PlayShuffleRow(
          onPlay: songs.isEmpty ? null : () => SongListPage.play(context, songs),
          onShuffle: songs.length > 1 ? () => SongListPage.play(context, songs, shuffle: true) : null,
          icons: [if (kDownloadsEnabled) DownloadAllButton(songs: () async => songs)],
        ),
      ),
      Expanded(
        child: ListPanel(
          child: ListView.builder(
            padding: EdgeInsets.only(bottom: AmbientPage.bottomPadding(context)),
            itemCount: songs.length,
            itemBuilder: (context, i) => SongItem(song: songs[i], songs: songs, index: i),
          ),
        ),
      ),
    ]);
  }
}
