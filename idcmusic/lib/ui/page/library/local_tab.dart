import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

String _plural(int n, String one, String many) => '$n ${n == 1 ? one : many}';

/// Texto del aviso tras importar.
String importSummary(ImportResult r) {
  if (r.isEmpty) return 'No se importó nada';
  final parts = <String>[
    _plural(r.added, 'canción importada', 'canciones importadas'),
    if (r.skipped > 0) '${r.skipped} ya ${r.skipped == 1 ? 'estaba' : 'estaban'}',
    if (r.failed > 0) '${r.failed} ${r.failed == 1 ? 'falló' : 'fallaron'}',
  ];
  return parts.join(' · ');
}

/// Abre el selector, importa y avisa con un snackbar.
Future<void> importLocalWithFeedback(BuildContext context) async {
  final model = context.read<LocalSongsModel>();
  final messenger = ScaffoldMessenger.of(context);
  final result = await model.importFiles();
  messenger.showSnackBar(SnackBar(content: Text(importSummary(result))));
}

/// Botón "Importar archivos"; muestra un indicador mientras copia.
class ImportLocalButton extends StatelessWidget {
  const ImportLocalButton({super.key});

  @override
  Widget build(BuildContext context) {
    final importing = context.watch<LocalSongsModel>().importing;
    return FilledButton.icon(
      onPressed: importing ? null : () => importLocalWithFeedback(context),
      icon: importing
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.library_music_outlined),
      label: Text(importing ? 'Importando…' : 'Importar archivos'),
    );
  }
}

/// Pestaña "Locales" de la biblioteca: audios importados del teléfono.
class LocalTab extends StatefulWidget {
  const LocalTab({super.key});

  @override
  State<LocalTab> createState() => _LocalTabState();
}

class _LocalTabState extends State<LocalTab> with AutomaticKeepAliveClientMixin {
  bool _manage = false;
  final Set<String> _selected = {};

  String _id(Song s) => '${s.songid}';

  @override
  bool get wantKeepAlive => true;

  void _toggle(Song s) =>
      setState(() => _selected.contains(_id(s)) ? _selected.remove(_id(s)) : _selected.add(_id(s)));

  Future<void> _deleteSelected(LocalSongsModel model) async {
    final toDelete = model.songs.where((s) => _selected.contains(_id(s))).toList();
    if (toDelete.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quitar archivos locales'),
        content: Text('¿Quitar ${_plural(toDelete.length, 'canción', 'canciones')} de la app? '
            'El archivo original de tu teléfono no se toca.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Quitar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await model.removeMany(toDelete);
    if (!mounted) return;
    setState(() {
      _selected.clear();
      if (model.songs.isEmpty) _manage = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(_plural(toDelete.length, 'canción quitada', 'canciones quitadas')),
    ));
  }

  Widget _manageRow(BuildContext context, Song s) {
    final checked = _selected.contains(_id(s));
    return ListTile(
      dense: true,
      leading: Checkbox(value: checked, onChanged: (_) => _toggle(s)),
      title: Text(s.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      subtitle: Text(s.author ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
      onTap: () => _toggle(s),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final model = context.watch<LocalSongsModel>();
    final songs = model.songs;

    if (songs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.folder_open, size: 48, color: AppPalette.mutedOf(context)),
            const SizedBox(height: 12),
            Text('Sin archivos locales', style: GetTextStyle.L(context)),
            const SizedBox(height: 6),
            Text('Importa canciones de tu teléfono para escucharlas aquí junto al resto.',
                textAlign: TextAlign.center, style: GetTextStyle.S(context)),
            const SizedBox(height: 16),
            const ImportLocalButton(),
          ]),
        ),
      );
    }

    final allSelected = songs.every((s) => _selected.contains(_id(s)));
    final mb = (model.totalBytes / (1024 * 1024)).toStringAsFixed(0);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(children: [
          Expanded(
            child: Text(
              _manage
                  ? '${_selected.length} de ${songs.length} seleccionadas'
                  : '${_plural(songs.length, 'canción', 'canciones')} · $mb MB',
              style: GetTextStyle.S(context),
            ),
          ),
          if (_manage)
            TextButton(
              onPressed: () => setState(() {
                if (allSelected) {
                  _selected.clear();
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
              onPressed: _selected.isEmpty ? null : () => _deleteSelected(model),
              icon: const Icon(Icons.delete_outline),
              label: Text(_selected.isEmpty
                  ? 'Quitar seleccionadas'
                  : 'Quitar ${_plural(_selected.length, 'seleccionada', 'seleccionadas')}'),
            ),
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(children: [
            const SizedBox(width: double.infinity, child: ImportLocalButton()),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => SongListPage.play(context, songs),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Reproducir'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => SongListPage.play(context, songs, shuffle: true),
                  icon: const Icon(Icons.shuffle),
                  label: const Text('Aleatorio'),
                ),
              ),
            ]),
          ]),
        ),
      Expanded(
        child: ListView.builder(
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: songs.length,
          itemBuilder: (context, i) =>
              _manage ? _manageRow(context, songs[i]) : SongItem(song: songs[i], songs: songs, index: i),
        ),
      ),
    ]);
  }
}
