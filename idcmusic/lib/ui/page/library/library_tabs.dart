import 'dart:io';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/ui/widgets/labeled_action_button.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

export 'package:church_of_christ/ui/page/library/local_tab.dart';

Widget _chips<T>(List<(T, String)> options, T value, ValueChanged<T> onChanged) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(spacing: 8, children: [
        for (final o in options)
          ChoiceChip(label: Text(o.$2), selected: o.$1 == value, onSelected: (_) => onChanged(o.$1)),
      ]),
    );

Widget _search(String hint, ValueChanged<String> onChanged) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: TextField(
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: const Icon(Icons.search),
          isDense: true,
          filled: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        ),
      ),
    );

Widget _header(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(children: [
        Text(text.toUpperCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1, color: AppPalette.mutedOf(context))),
        const SizedBox(width: 12),
        const Expanded(child: Divider(height: 1)),
      ]),
    );

String _plural(int n, String one, String many) => '$n ${n == 1 ? one : many}';

// ---------------------------------------------------------------- Álbumes

class AlbumsTab extends StatefulWidget {
  final Catalog catalog;
  const AlbumsTab({super.key, required this.catalog});

  @override
  State<AlbumsTab> createState() => _AlbumsTabState();
}

class _AlbumsTabState extends State<AlbumsTab> with AutomaticKeepAliveClientMixin {
  CollectionSort _sort = CollectionSort.recent;

  @override
  bool get wantKeepAlive => true;

  Widget _card(BuildContext context, Collection c, double w, {bool empty = false}) {
    final cat = widget.catalog;
    final songs = cat.songsOfCollection(c);
    final dur = Catalog.durationOf(songs);
    final info = [
      _plural(songs.length, 'canción', 'canciones'),
      if (dur != null) Catalog.formatDuration(dur),
    ].join(' · ');
    final card = InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AlbumsPage(c))),
      child: SizedBox(
        width: w,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CoverArt(imageUrl: c.path_image, label: c.name_collection ?? '', seed: c.id, size: w, radius: 16),
          const SizedBox(height: 6),
          Text(c.name_collection ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: GetTextStyle.M(context)),
          Text(c.fullname ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: GetTextStyle.S(context)),
          Text(empty ? 'SIN CANCIONES' : info,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: GetTextStyle.S(context)),
        ]),
      ),
    );
    return empty ? Opacity(opacity: 0.45, child: card) : card;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cat = widget.catalog;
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
      final w = (box.maxWidth - pad * 2 - gap) / 2;
      return ListView(padding: const EdgeInsets.only(top: 8, bottom: 24), children: [
        _chips<CollectionSort>(const [
          (CollectionSort.recent, 'Recientes'),
          (CollectionSort.alpha, 'A–Z'),
          (CollectionSort.artist, 'Por artista'),
        ], _sort, (v) => setState(() => _sort = v)),
        for (final s in sections) ...[
          if (s.$1 != null) _header(context, s.$1!),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: pad, vertical: 4),
            child: Wrap(spacing: gap, runSpacing: 16, children: [
              for (final c in s.$2) _card(context, c, w, empty: cat.songsOfCollection(c).isEmpty),
            ]),
          ),
        ],
      ]);
    });
  }
}

// --------------------------------------------------------------- Artistas

class ArtistsTab extends StatefulWidget {
  final Catalog catalog;
  const ArtistsTab({super.key, required this.catalog});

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
    final list = widget.catalog
        .artistsSorted(_sort)
        .where((a) => q.isEmpty || Catalog.normalize(a.name).contains(q))
        .toList();
    String? last;
    final rows = <Widget>[];
    for (final a in list) {
      if (_sort == ArtistSort.alpha) {
        final l = a.name == Catalog.unknownArtist ? '' : Catalog.letterOf(a.name);
        if (l != last) {
          last = l;
          if (l.isNotEmpty) rows.add(_header(context, l));
        }
      }
      final sub = [
        _plural(a.songs.length, 'canción', 'canciones'),
        _plural(a.albums.length, 'álbum', 'álbumes'),
        if (a.appearsIn.isNotEmpty) 'aparece en ${a.appearsIn.length}',
      ].join(' · ');
      rows.add(ListTile(
        leading: CoverArt(circle: true, size: 52, imageUrl: a.image, label: a.name, seed: a.id),
        title: Text(a.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => ArtistDetailPage.open(context, a.name),
      ));
    }
    return Column(children: [
      _search('Filtrar artistas', (v) => setState(() => _query = v)),
      _chips<ArtistSort>(const [(ArtistSort.alpha, 'A–Z'), (ArtistSort.mostSongs, 'Más canciones')], _sort,
          (v) => setState(() => _sort = v)),
      Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 24), children: rows)),
    ]);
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
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Expanded(
            child: LabeledActionButton(
              onPressed: songs.isEmpty ? null : () => SongListPage.play(context, songs),
              icon: Icons.play_arrow,
              label: 'Reproducir',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: LabeledActionButton(
              onPressed: songs.isEmpty ? null : () => SongListPage.play(context, songs, shuffle: true),
              icon: Icons.shuffle,
              label: 'Aleatorio',
            ),
          ),
          if (!Platform.isIOS) ...[
            const SizedBox(width: 12),
            DownloadAllButton(songs: () async => songs, outlined: true),
          ],
        ]),
      ),
      Expanded(
        child: ListView.builder(
          itemCount: songs.length,
          itemBuilder: (context, i) => SongItem(song: songs[i], songs: songs, index: i),
        ),
      ),
    ]);
  }
}

// ------------------------------------------------------------- Descargadas

enum _DlSort { album, alpha, recent }

class DownloadsTab extends StatefulWidget {
  const DownloadsTab({super.key});

  @override
  State<DownloadsTab> createState() => _DownloadsTabState();
}

class _DownloadsTabState extends State<DownloadsTab> with AutomaticKeepAliveClientMixin {
  _DlSort _sort = _DlSort.album;
  String _query = '';
  bool _manage = false;
  final Set<String> _selected = {};

  String _id(Song s) => '${s.songid}';

  Future<void> _deleteSelected(DownloadModel dm, List<Song> all) async {
    final toDelete = all.where((s) => _selected.contains(_id(s))).toList();
    if (toDelete.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar descargas'),
        content: Text(
            '¿Eliminar ${_plural(toDelete.length, 'canción descargada', 'canciones descargadas')}? '
            'Seguirán disponibles en línea.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await dm.removeMany(toDelete);
    if (!mounted) return;
    setState(() {
      _selected.clear();
      if (dm.downloadSong.isEmpty) _manage = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('${_plural(toDelete.length, 'descarga eliminada', 'descargas eliminadas')}'),
    ));
  }

  Widget _manageRow(BuildContext context, Song s) {
    final checked = _selected.contains(_id(s));
    return ListTile(
      dense: true,
      leading: Checkbox(
        value: checked,
        onChanged: (_) => setState(() => checked ? _selected.remove(_id(s)) : _selected.add(_id(s))),
      ),
      title: Text(s.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      subtitle: Text(s.author ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
      onTap: () => setState(() => checked ? _selected.remove(_id(s)) : _selected.add(_id(s))),
    );
  }

  @override
  bool get wantKeepAlive => true;

  String _size(DownloadModel dm, List<Song> songs) {
    var bytes = 0;
    for (final s in songs) {
      try {
        final p = dm.localPathFor(s);
        if (p != null) bytes += File(p).lengthSync();
      } catch (_) {}
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(0)} MB';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final dm = context.watch<DownloadModel>();
    final all = dm.downloadSong;
    final q = Catalog.normalize(_query);
    var songs = all
        .where((s) =>
            q.isEmpty ||
            Catalog.normalize('${s.title ?? ''} ${s.author ?? ''} ${s.name_collection ?? ''}').contains(q))
        .toList();
    switch (_sort) {
      case _DlSort.alpha:
        songs.sort((a, b) => Catalog.normalize(a.title ?? '').compareTo(Catalog.normalize(b.title ?? '')));
      case _DlSort.recent:
        songs = songs.reversed.toList();
      case _DlSort.album:
        final byAlbum = <String, List<Song>>{};
        for (final s in songs) {
          final k = '${s.name_collection ?? ''}'.trim();
          byAlbum.putIfAbsent(k.isEmpty ? 'Sin álbum' : k, () => []).add(s);
        }
        songs = [for (final e in byAlbum.values) ...e];
    }

    if (all.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.cloud_download_outlined, size: 48, color: AppPalette.mutedOf(context)),
            const SizedBox(height: 12),
            Text('No tienes descargas', style: GetTextStyle.L(context)),
            const SizedBox(height: 6),
            Text('Descarga canciones con el icono de nube en cualquier lista',
                textAlign: TextAlign.center, style: GetTextStyle.S(context)),
          ]),
        ),
      );
    }

    final rows = <Widget>[];
    String? lastAlbum;
    for (var i = 0; i < songs.length; i++) {
      if (_sort == _DlSort.album) {
        final k = '${songs[i].name_collection ?? ''}'.trim();
        final name = k.isEmpty ? 'Sin álbum' : k;
        if (name != lastAlbum) {
          lastAlbum = name;
          final n = songs.where((s) {
            final t = '${s.name_collection ?? ''}'.trim();
            return (t.isEmpty ? 'Sin álbum' : t) == name;
          }).length;
          rows.add(_header(context, '$name ($n)'));
        }
      }
      rows.add(_manage ? _manageRow(context, songs[i]) : SongItem(song: songs[i], songs: songs, index: i));
    }

    final allSelected = songs.isNotEmpty && songs.every((s) => _selected.contains(_id(s)));
    return Column(children: [
      _search('Buscar en descargadas', (v) => setState(() => _query = v)),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Expanded(
            child: Text(
              _manage
                  ? '${_selected.length} de ${all.length} seleccionadas'
                  : '${_plural(all.length, 'canción', 'canciones')} · ${_size(dm, all)}',
              style: GetTextStyle.S(context),
            ),
          ),
          if (_manage)
            TextButton(
              onPressed: () => setState(() {
                if (allSelected) {
                  _selected.removeAll(songs.map(_id));
                } else {
                  _selected.addAll(songs.map(_id));
                }
              }),
              child: Text(allSelected ? 'Ninguna' : 'Todas'),
            ),
          TextButton(
            onPressed: () => setState(() {
              _manage = !_manage;
              _selected.clear();
            }),
            child: Text(_manage ? 'Listo' : 'Administrar'),
          ),
        ]),
      ),
      if (_manage)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _selected.isEmpty ? null : () => _deleteSelected(dm, all),
              icon: const Icon(Icons.delete_outline),
              label: Text(_selected.isEmpty
                  ? 'Eliminar seleccionadas'
                  : 'Eliminar ${_plural(_selected.length, 'seleccionada', 'seleccionadas')}'),
            ),
          ),
        )
      else
        _chips<_DlSort>(const [
          (_DlSort.album, 'Por álbum'),
          (_DlSort.alpha, 'A–Z'),
          (_DlSort.recent, 'Recientes'),
        ], _sort, (v) => setState(() => _sort = v)),
      Expanded(child: ListView(padding: const EdgeInsets.only(bottom: 24), children: rows)),
    ]);
  }
}
