import 'dart:io';

import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Lista de canciones ya cargadas (un tema, "todas las canciones", lo de un
/// artista…) con Reproducir / Aleatorio y filtro local opcional.
class SongListPage extends StatefulWidget {
  final String title;
  final String? subtitle;
  final List<Song> songs;
  final bool searchable;

  const SongListPage({super.key, required this.title, required this.songs, this.subtitle, this.searchable = true});

  static void open(BuildContext context, {required String title, required List<Song> songs, String? subtitle}) {
    Navigator.of(context).push(SlideLeftRouteBuilder(SongListPage(title: title, songs: songs, subtitle: subtitle)));
  }

  /// Arma la cola en el [SongModel] y abre el reproductor.
  static void play(BuildContext context, List<Song> queue, {int index = 0, bool shuffle = false}) {
    if (queue.isEmpty) return;
    final list = shuffle ? (List<Song>.from(queue)..shuffle()) : queue;
    final songModel = context.read<SongModel>();
    songModel.setSongs(list, context);
    songModel.setCurrentIndex(shuffle ? 0 : index);
    Navigator.push(context, MaterialPageRoute(builder: (_) => const PlayPage(nowPlay: true)));
  }

  @override
  State<SongListPage> createState() => _SongListPageState();
}

class _SongListPageState extends State<SongListPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final songModel = context.watch<SongModel>();
    final accent = Theme.of(context).colorScheme.secondary;
    final visible = _query.isEmpty
        ? widget.songs
        : widget.songs.where((s) => _matches(s, _query)).toList();
    final n = widget.songs.length;
    final style = OutlinedButton.styleFrom(
      foregroundColor: accent,
      side: BorderSide(color: accent),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      minimumSize: const Size(0, 44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppBarCarrousel(title: widget.title),
            // Subtítulo arriba y acciones debajo: así Reproducir, Aleatorio y
            // Descargar caben en un teléfono de 360dp sin desbordar.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(widget.subtitle ?? '$n ${n == 1 ? "canción" : "canciones"}', style: GetTextStyle.S(context)),
              ),
            ),
            if (n > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: style,
                        onPressed: () => SongListPage.play(context, widget.songs),
                        icon: const Icon(Icons.play_arrow, size: 18),
                        label: const Text('Reproducir'),
                      ),
                    ),
                    if (n > 1) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: style,
                          onPressed: () => SongListPage.play(context, widget.songs, shuffle: true),
                          icon: const Icon(Icons.shuffle, size: 18),
                          label: const Text('Aleatorio'),
                        ),
                      ),
                    ],
                    if (!Platform.isIOS) ...[
                      const SizedBox(width: 8),
                      DownloadAllButton(songs: () async => widget.songs, outlined: true),
                    ],
                  ],
                ),
              ),
            if (widget.searchable && n > 8)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Filtrar',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(24))),
                  ),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ),
            Expanded(
              child: visible.isEmpty
                  ? Center(child: Text(n == 0 ? 'No hay canciones' : 'Sin resultados', style: GetTextStyle.M(context)))
                  : ListView.builder(
                      padding: const EdgeInsets.only(top: 8, bottom: 16),
                      itemCount: visible.length,
                      itemBuilder: (context, i) => SongItem(song: visible[i], songs: visible, index: i),
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: songModel.hasSongs ? BottomAppBar(child: PlayerWidget(songModel)) : null,
    );
  }

  static bool _matches(Song s, String q) {
    final k = q.toLowerCase();
    return (s.title ?? '').toLowerCase().contains(k) ||
        (s.author ?? '').toLowerCase().contains(k) ||
        '${s.name_collection ?? ''}'.toLowerCase().contains(k);
  }
}

/// "Descargar todo": pide confirmación, descarga las que falten con
/// [DownloadModel.downloadMany] y avisa el resultado. Mientras haya descargas
/// en curso muestra un indicador. [songs] se pide al pulsar, para que el
/// álbum pueda cargarlas en ese momento.
class DownloadAllButton extends StatefulWidget {
  final Future<List<Song>> Function() songs;

  /// `true`: botón cuadrado con borde (junto a Reproducir / Aleatorio);
  /// `false`: [IconButton] simple (barras y cabeceras).
  final bool outlined;

  const DownloadAllButton({super.key, required this.songs, this.outlined = false});

  @override
  State<DownloadAllButton> createState() => _DownloadAllButtonState();
}

class _DownloadAllButtonState extends State<DownloadAllButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
    final working = _busy || context.watch<DownloadModel>().inProgressCount > 0;
    final icon = working
        ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: accent))
        : const Icon(Icons.download_for_offline_outlined, size: 22);
    final onPressed = _busy ? null : () => _run(context);
    if (!widget.outlined) {
      return IconButton(tooltip: 'Descargar todo', color: accent, onPressed: onPressed, icon: icon);
    }
    return Tooltip(
      message: 'Descargar todo',
      child: SizedBox(
        width: 44,
        height: 44,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: accent,
            side: BorderSide(color: accent),
            padding: EdgeInsets.zero,
            minimumSize: const Size(44, 44),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
          onPressed: onPressed,
          child: icon,
        ),
      ),
    );
  }

  Future<void> _run(BuildContext context) async {
    final dm = context.read<DownloadModel>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final List<Song> songs;
      try {
        songs = await widget.songs();
      } catch (_) {
        messenger.showSnackBar(const SnackBar(content: Text('No se pudo cargar la lista de canciones')));
        return;
      }
      final pending = dm.pendingCount(songs);
      if (pending == 0) {
        messenger.showSnackBar(SnackBar(
            content: Text(songs.isEmpty ? 'No hay canciones para descargar' : 'Ya están todas descargadas')));
        return;
      }
      if (!context.mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Descargar $pending ${pending == 1 ? 'canción' : 'canciones'}'),
          content: const Text('Se guardan en este dispositivo para escucharlas sin conexión.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Descargar')),
          ],
        ),
      );
      if (ok != true) return;
      final r = await dm.downloadMany(songs);
      messenger.showSnackBar(SnackBar(content: Text(downloadResultMessage(r))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

/// Texto para el aviso tras [DownloadModel.downloadMany].
String downloadResultMessage(DownloadBatchResult r) {
  if (r.blocked && r.done == 0) return const DownloadBlocked().message;
  final parts = <String>[
    '${r.done} ${r.done == 1 ? 'canción descargada' : 'canciones descargadas'}',
    if (r.failed > 0) '${r.failed} ${r.failed == 1 ? 'falló' : 'fallaron'}',
    if (r.blocked) 'se pausó sin wifi',
  ];
  return parts.join(' · ');
}
