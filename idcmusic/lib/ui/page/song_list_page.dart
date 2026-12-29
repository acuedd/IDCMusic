import 'package:church_of_christ/utils/downloads_flag.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/download_feedback.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/play_shuffle_row.dart';
import 'package:church_of_christ/ui/widgets/result_section.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/ui/widgets/song_list_controls.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Lista de canciones ya cargadas (un tema, "todas las canciones", lo de un
/// artista, una lista inteligente…) con Reproducir / Aleatorio y filtro local
/// opcional.
class SongListPage extends StatefulWidget {
  final String title;

  /// De dónde sale la lista; el número de canciones se añade siempre.
  final String? subtitle;
  final List<Song> songs;
  final bool searchable;

  /// Lista calculada: lleva la etiqueta «LISTA INTELIGENTE».
  final bool smart;

  /// Escuchas por `songid`, para ponerlas al final de cada fila.
  final Map<int, int>? plays;

  const SongListPage(
      {super.key,
      required this.title,
      required this.songs,
      this.subtitle,
      this.searchable = true,
      this.smart = false,
      this.plays});

  static void open(BuildContext context,
      {required String title,
      required List<Song> songs,
      String? subtitle,
      bool searchable = true,
      bool smart = false,
      Map<int, int>? plays}) {
    Navigator.of(context).push(SlideLeftRouteBuilder(SongListPage(
        title: title, songs: songs, subtitle: subtitle, searchable: searchable, smart: smart, plays: plays)));
  }

  /// Las escuchas de [history] como las espera [plays].
  static Map<int, int> playsOf(HistoryModel history) => {
        for (final e in history.entries)
          if (_idOf(e.song) case final id? when e.count > 0) id: e.count,
      };

  /// El servidor manda el id como texto o como número; el de un archivo del
  /// teléfono no es un número y no cuenta.
  static int? _idOf(Song song) => int.tryParse('${song.songid}');

  /// Arma la cola en el [SongModel] y abre el reproductor. Con [shuffle] suena
  /// una muestra de como mucho [SongModel.shuffleMax] canciones.
  static void play(BuildContext context, List<Song> queue, {int index = 0, bool shuffle = false}) {
    if (queue.isEmpty) return;
    final songModel = context.read<SongModel>();
    final list = shuffle ? songModel.shuffled(queue) : queue;
    songModel.setSongs(list, context);
    songModel.setCurrentIndex(shuffle ? 0 : index);
    Navigator.push(context, MaterialPageRoute(builder: (_) => const PlayPage(nowPlay: true)));
  }

  @override
  State<SongListPage> createState() => _SongListPageState();
}

class _SongListPageState extends State<SongListPage> {
  @override
  Widget build(BuildContext context) {
    return AmbientPage(
      child: SongListFilter(
        screenKey: 'song_list',
        songs: widget.songs,
        showText: widget.searchable && widget.songs.length > 8,
        builder: _build,
      ),
    );
  }

  Widget _build(BuildContext context, List<Song> visible, Widget controls) {
    final n = widget.songs.length;
    return Column(children: [
      GlassTitleBar(
        title: '',
        actions: [if (kDownloadsEnabled && n > 0) DownloadAllButton(songs: () async => widget.songs)],
      ),
      Expanded(
        // La cabecera se va con el desplazamiento: en un teléfono pequeño, o
        // con el teclado abierto, dejaría la lista en un par de filas.
        child: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverToBoxAdapter(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _Header(title: widget.title, subtitle: widget.subtitle, count: n, smart: widget.smart),
                if (n > 0)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: PlayShuffleRow(
                      onPlay: visible.isEmpty ? null : () => SongListPage.play(context, visible),
                      onShuffle: n > 1 ? () => SongListPage.play(context, visible, shuffle: true) : null,
                    ),
                  ),
                if (n > 1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: GlassSurface(
                      blur: false,
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Align(alignment: Alignment.centerLeft, heightFactor: 1, child: controls),
                    ),
                  ),
              ]),
            ),
          ],
          body: visible.isEmpty
              ? SafeArea(
                  top: false,
                  child: Center(
                      child: Text(n == 0 ? 'No hay canciones' : 'Sin resultados', style: GetTextStyle.M(context))),
                )
              : ListPanel(
                  child: ListView.builder(
                    padding: EdgeInsets.only(top: 6, bottom: AmbientPage.bottomPadding(context)),
                    itemCount: visible.length,
                    itemBuilder: (context, i) => _row(context, visible, i),
                  ),
                ),
        ),
      ),
    ]);
  }

  Widget _row(BuildContext context, List<Song> visible, int i) {
    final item = SongItem(song: visible[i], songs: visible, index: i);
    final count = widget.plays?[SongListPage._idOf(visible[i])] ?? 0;
    if (count == 0) return item;
    // Las escuchas ocupan el margen derecho de la fila: en una columna propia
    // dejarían el título en unas pocas letras.
    return Stack(children: [
      Padding(padding: const EdgeInsets.only(right: 24), child: item),
      Positioned(
        right: 12,
        top: 0,
        bottom: 0,
        child: IgnorePointer(
          child: Center(
            child: Text('$count×',
                semanticsLabel: '$count ${count == 1 ? 'escucha' : 'escuchas'}',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.mutedOf(context),
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ),
        ),
      ),
    ]);
  }
}

/// Título de la lista con su número de canciones, directamente sobre el fondo.
class _Header extends StatelessWidget {
  final String title;
  final String? subtitle;
  final int count;
  final bool smart;
  const _Header({required this.title, this.subtitle, required this.count, required this.smart});

  @override
  Widget build(BuildContext context) {
    final accent = AppPalette.accentOnOf(context);
    final songs = '$count ${count == 1 ? 'canción' : 'canciones'}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(children: [
        if (smart) ...[
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(Icons.auto_awesome, size: 28, color: accent),
          ),
          const SizedBox(width: 14),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (smart)
              Text('LISTA INTELIGENTE',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.2, color: accent)),
            Semantics(
              header: true,
              child: Text(title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 22, height: 1.2, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 4),
            Text(subtitle == null ? songs : '$subtitle · $songs',
                style: TextStyle(fontSize: 13, color: mutedOnAmbientOf(context))),
          ]),
        ),
      ]),
    );
  }
}

/// "Descargar todo": pide confirmación, descarga las que falten con
/// [DownloadModel.downloadMany] y avisa el resultado. Mientras haya descargas
/// en curso muestra un indicador. [songs] se pide al pulsar, para que el
/// álbum pueda cargarlas en ese momento.
class DownloadAllButton extends StatefulWidget {
  final Future<List<Song>> Function() songs;

  const DownloadAllButton({super.key, required this.songs});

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
    return IconButton(
        tooltip: 'Descargar todo', color: accent, onPressed: _busy ? null : () => _run(context), icon: icon);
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
