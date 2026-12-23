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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppBarCarrousel(title: widget.title),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(widget.subtitle ?? '$n ${n == 1 ? "canción" : "canciones"}', style: GetTextStyle.S(context)),
                  ),
                  if (n > 0)
                    OutlinedButton.icon(
                      style: style,
                      onPressed: () => SongListPage.play(context, widget.songs),
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: const Text('Reproducir'),
                    ),
                  if (n > 1) const SizedBox(width: 8),
                  if (n > 1)
                    OutlinedButton.icon(
                      style: style,
                      onPressed: () => SongListPage.play(context, widget.songs, shuffle: true),
                      icon: const Icon(Icons.shuffle, size: 18),
                      label: const Text('Aleatorio'),
                    ),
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
