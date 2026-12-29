part of 'library_tabs.dart';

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
        content: Text('¿Eliminar ${_plural(toDelete.length, 'canción descargada', 'canciones descargadas')}? '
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
      content: Text(_plural(toDelete.length, 'descarga eliminada', 'descargas eliminadas')),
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
      title: Text(s.title ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      subtitle: Text(s.author ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
      onTap: () => setState(() => checked ? _selected.remove(_id(s)) : _selected.add(_id(s))),
    );
  }

  @override
  bool get wantKeepAlive => true;

  static String _albumOf(Song s) {
    final k = '${s.name_collection ?? ''}'.trim();
    return k.isEmpty ? 'Sin álbum' : k;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final dm = context.watch<DownloadModel>();
    final all = dm.downloadSong;
    final q = Catalog.normalize(_query);
    var songs = all
        .where((s) =>
            q.isEmpty || Catalog.normalize('${s.title ?? ''} ${s.author ?? ''} ${s.name_collection ?? ''}').contains(q))
        .toList();
    switch (_sort) {
      case _DlSort.alpha:
        songs.sort((a, b) => Catalog.normalize(a.title ?? '').compareTo(Catalog.normalize(b.title ?? '')));
      case _DlSort.recent:
        songs = songs.reversed.toList();
      case _DlSort.album:
        final byAlbum = <String, List<Song>>{};
        for (final s in songs) {
          byAlbum.putIfAbsent(_albumOf(s), () => []).add(s);
        }
        songs = [for (final e in byAlbum.values) ...e];
    }

    if (all.isEmpty) {
      return const SafeArea(
        top: false,
        child: EmptyState(
          icon: Icons.cloud_download_outlined,
          title: 'Aún no tienes descargas',
          message: 'Descarga canciones con el icono de nube en cualquier lista',
          action: ExploreCatalogButton(),
        ),
      );
    }

    // Conteo por álbum calculado una vez, no una pasada por encabezado.
    final perAlbum = <String, int>{};
    if (_sort == _DlSort.album) {
      for (final s in songs) {
        perAlbum.update(_albumOf(s), (n) => n + 1, ifAbsent: () => 1);
      }
    }
    final rows = <_Row<Song>>[];
    String? lastAlbum;
    for (var i = 0; i < songs.length; i++) {
      if (_sort == _DlSort.album) {
        final name = _albumOf(songs[i]);
        if (name != lastAlbum) {
          lastAlbum = name;
          rows.add(_Header('$name (${perAlbum[name]})'));
        }
      }
      rows.add(_Item(songs[i], i));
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
                  : '${_plural(all.length, 'canción', 'canciones')} · '
                      '${(dm.totalBytes / (1024 * 1024)).toStringAsFixed(0)} MB',
              style: GetTextStyle.S(context).copyWith(color: mutedOnAmbientOf(context)),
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
      Expanded(
        child: ListPanel(
          child: ListView.builder(
            padding: EdgeInsets.only(bottom: AmbientPage.bottomPadding(context)),
            itemCount: rows.length,
            itemBuilder: (context, i) => switch (rows[i]) {
              _Header(:final text) => _header(context, text),
              _Item(:final value, :final index) =>
                _manage ? _manageRow(context, value) : SongItem(song: value, songs: songs, index: index),
            },
          ),
        ),
      ),
    ]);
  }
}
