import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/base_repository.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Selector de canciones del catálogo para agregar varias a una lista de una
/// sola vez. Carga el catálogo con `fetchShongList` (sin paginar) y filtra en
/// memoria por título, autor o álbum.
class SongPickerSheet extends StatefulWidget {
  final Playlist playlist;
  const SongPickerSheet({super.key, required this.playlist});

  static Future<void> show(BuildContext context, Playlist playlist) {
    final model = context.read<PlaylistsModel>();
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ChangeNotifierProvider<PlaylistsModel>.value(
        value: model,
        child: SongPickerSheet(playlist: playlist),
      ),
    );
  }

  @override
  State<SongPickerSheet> createState() => _SongPickerSheetState();
}

class _SongPickerSheetState extends State<SongPickerSheet> {
  final _selected = <Song>[];
  String _query = '';
  List<Song>? _catalog;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final data = await BaseRepository.fetchShongList(limitFrom: '0', limitTo: '1000');
      if (!mounted) return;
      setState(() => _catalog = withoutChoral(convertResponseToListSong(data['resources'] ?? [])));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'No se pudo cargar el catálogo. Revisa tu conexión.');
    }
  }

  bool _matches(Song s) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return (s.title ?? '').toLowerCase().contains(q) ||
        (s.author ?? '').toLowerCase().contains(q) ||
        '${s.name_collection ?? ''}'.toLowerCase().contains(q);
  }

  bool _isSelected(Song s) => _selected.any((e) => Playlist.idOf(e) == Playlist.idOf(s));

  Future<void> _confirm() async {
    final model = context.read<PlaylistsModel>();
    final added = await model.addSongs(widget.playlist.id, _selected);
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(added == 0
          ? 'Ya estaban en la lista'
          : '$added ${added == 1 ? "canción agregada" : "canciones agregadas"}'),
      duration: const Duration(seconds: 2),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
    final playlist = context.watch<PlaylistsModel>().byId(widget.playlist.id) ?? widget.playlist;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      builder: (context, scroll) {
        final catalog = _catalog;
        final visible = catalog?.where(_matches).toList() ?? const <Song>[];
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Agregar a "${playlist.name}"',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: GetTextStyle.L(context)),
                  ),
                  FilledButton(
                    onPressed: _selected.isEmpty ? null : _confirm,
                    child: Text(_selected.isEmpty ? 'Agregar' : 'Agregar (${_selected.length})'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Buscar por título, autor o álbum',
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
                ),
                onChanged: (v) => setState(() => _query = v.trim()),
              ),
            ),
            Expanded(
              child: _error != null
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_error!, textAlign: TextAlign.center, style: GetTextStyle.M(context)),
                        const SizedBox(height: 12),
                        OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
                      ]),
                    )
                  : catalog == null
                      ? const Center(child: CircularProgressIndicator())
                      : visible.isEmpty
                          ? Center(child: Text('Sin resultados', style: GetTextStyle.M(context)))
                          : ListView.builder(
                              controller: scroll,
                              itemCount: visible.length,
                              itemBuilder: (context, i) {
                                final s = visible[i];
                                final already = playlist.contains(s);
                                final sel = _isSelected(s);
                                return CheckboxListTile(
                                  value: already || sel,
                                  onChanged: already
                                      ? null
                                      : (_) => setState(() {
                                            if (sel) {
                                              _selected.removeWhere((e) => Playlist.idOf(e) == Playlist.idOf(s));
                                            } else {
                                              _selected.add(s);
                                            }
                                          }),
                                  activeColor: accent,
                                  secondary: SongPickerThumb(pic: s.pic),
                                  title: Text(s.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                                      style: GetTextStyle.M(context)),
                                  subtitle: Text(already ? 'Ya está en la lista' : (s.author ?? ''),
                                      maxLines: 1, overflow: TextOverflow.ellipsis, style: GetTextStyle.S(context)),
                                );
                              },
                            ),
            ),
          ],
        );
      },
    );
  }
}

/// Miniatura de 44 px del selector, decodificada a su tamaño físico para no
/// cargar portadas a resolución completa en una lista de hasta 1000 cantos.
class SongPickerThumb extends StatelessWidget {
  final String? pic;
  const SongPickerThumb({super.key, required this.pic});

  static const double size = 44;

  @override
  Widget build(BuildContext context) {
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
          width: size,
          height: size,
          child: Utils.image(pic, fit: BoxFit.cover, cacheWidth: px, cacheHeight: px)),
    );
  }
}
