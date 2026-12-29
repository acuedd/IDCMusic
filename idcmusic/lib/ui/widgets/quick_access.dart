import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/library/library_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/home_sections.dart';
import 'package:church_of_christ/utils/downloads_flag.dart';
import 'package:church_of_christ/utils/text_scale.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Accesos rápidos de Inicio: aleatorio, descargadas, nuevas y recientes.
class QuickAccess extends StatelessWidget {
  final Catalog catalog;

  /// Fichas por fila como máximo; con menos fichas se reparten el ancho.
  final int maxPerRow;
  final EdgeInsets padding;
  const QuickAccess({
    super.key,
    required this.catalog,
    this.maxPerRow = 4,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  @override
  Widget build(BuildContext context) {
    final downloads = context.watch<DownloadModel>().downloadSong;
    final recent = context.watch<HomeModel>().songsRecently;
    final history = context.watch<HistoryModel>();
    final n = catalog.songs.length;
    String plural(int k, String one, String many) => '$k ${k == 1 ? one : many}';
    // Solo atajos que no están ya en la barra inferior: Favoritas y Listas
    // tienen su pestaña; estos son acciones, rincones de Biblioteca y el historial local.
    final cards = <Widget>[
      QuickCard(
        icon: Icons.shuffle,
        title: 'Aleatorio',
        subtitle: plural(n, 'canción', 'canciones'),
        onTap: n == 0 ? null : () => SongListPage.play(context, catalog.songs, shuffle: true),
      ),
      if (kDownloadsEnabled)
        QuickCard(
          icon: Icons.cloud_done_outlined,
          title: 'Descargadas',
          subtitle: downloads.isEmpty ? 'Sin conexión' : plural(downloads.length, 'canción', 'canciones'),
          onTap: () => LibraryPage.open(context, initialTab: 3),
        ),
      // Lo último que publicó el servidor (no lo que escuchaste: eso es
      // "Recientes", del historial local).
      QuickCard(
        icon: Icons.fiber_new_outlined,
        title: 'Nuevas',
        subtitle: recent.isEmpty ? 'Aún nada' : plural(recent.length, 'canción', 'canciones'),
        onTap: recent.isEmpty
            ? null
            : () => SongListPage.open(context,
                title: 'Nuevas',
                subtitle: 'Lo último que se publicó',
                songs: List<Song>.from(recent),
                smart: true,
                plays: SongListPage.playsOf(history)),
      ),
      if (!history.isEmpty) const HistoryQuickCard(),
    ];
    // Con la fuente del sistema agrandada, cuatro fichas en una fila dejan
    // los títulos en «Ale…»: van de dos en dos.
    final perRow = isLargeText(context) ? 2 : cards.length.clamp(1, maxPerRow);
    final rows = <Widget>[];
    for (var i = 0; i < cards.length; i += perRow) {
      final slice = cards.sublist(i, (i + perRow).clamp(0, cards.length));
      rows.add(Row(children: [
        for (var j = 0; j < slice.length; j++) ...[
          if (j > 0) const SizedBox(width: 10),
          slice[j],
        ],
        // Una ficha suelta en la última fila ocupa media fila, no toda.
        if (slice.length < perRow) ...[const SizedBox(width: 10), const Spacer()],
      ]));
    }
    return Padding(
      padding: padding,
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          rows[i],
        ],
      ]),
    );
  }
}
