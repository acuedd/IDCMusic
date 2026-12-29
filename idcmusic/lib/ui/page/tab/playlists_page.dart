import 'dart:math' as math;

import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/ui/page/rehearsal/repertoire_page.dart';
import 'package:church_of_christ/model/smart_lists.dart';
import 'package:church_of_christ/ui/page/choral_songs_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/page/playlists/playlist_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/empty_state.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/result_section.dart';
import 'package:church_of_christ/ui/widgets/playlists/playlist_dialogs.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Pestaña «Listas»: las inteligentes, las del usuario y, en modo ensayo, los
/// repertorios, cada grupo en su panel.
class PlaylistsPage extends StatelessWidget {
  /// Con [showBack] se abre como pantalla propia (desde Inicio) y no como pestaña.
  final bool showBack;
  const PlaylistsPage({super.key, this.showBack = false});

  /// Pide el nombre, crea la lista y la abre.
  static Future<void> _create(BuildContext context) async {
    final created = await PlaylistDialogs.createFlow(context);
    if (created != null && context.mounted) PlaylistPage.open(context, created.id);
  }

  /// Encabezado y panel de un grupo. Con muchas filas, en tramos seguidos: así
  /// la lista solo monta los cercanos.
  static List<Widget> _section(String title, List<Widget> rows) {
    const chunk = 20;
    return [
      ResultSection(title: title, continues: rows.length > chunk, children: rows.take(chunk).toList()),
      for (var i = chunk; i < rows.length; i += chunk)
        ResultPanel(
            first: false, last: i + chunk >= rows.length, children: rows.sublist(i, math.min(i + chunk, rows.length))),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final playlists = context.watch<PlaylistsModel>().playlists;
    final rehearsal = AppModeModel.watchMode(context) == AppMode.rehearsal;
    // Se recalculan en cada visita; no se guardan.
    final smart = SmartLists.build(
      catalog: context.watch<HomeModel>().catalog,
      history: context.watch<HistoryModel>().entries,
      favorites: context.watch<FavoriteModel>().favoriteSong,
      downloads: context.watch<DownloadModel>().downloadSong,
      recentlyAdded: context.watch<HomeModel>().songsRecently,
    );
    final muted = mutedOnAmbientOf(context);
    return AmbientPage(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-playlist',
        onPressed: () => _create(context),
        icon: const Icon(Icons.playlist_add),
        label: const Text('Nueva lista'),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(showBack ? 4 : 20, 16, 20, 0),
              child: Row(
                children: [
                  if (showBack)
                    IconButton(
                      tooltip: 'Atrás',
                      icon: Icon(Icons.arrow_back, color: muted),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  Expanded(child: Text('Mis listas', style: GetTextStyle.XL(context))),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
              child: Text(
                playlists.isEmpty
                    ? 'Se guardan solo en este dispositivo'
                    : '${playlists.length} ${playlists.length == 1 ? 'lista' : 'listas'} · solo en este dispositivo',
                style: GetTextStyle.S(context).copyWith(color: muted),
              ),
            ),
            Expanded(
              // Con el contexto de dentro de la página, que conoce lo que tapan
              // la barra y el mini reproductor.
              child: Builder(
                builder: (context) => ListView(
                  // Además, el alto del botón «Nueva lista».
                  padding: EdgeInsets.only(bottom: AmbientPage.bottomPadding(context) + 72),
                  children: [
                    if (rehearsal) const _RepertoiresSection(),
                    if (smart.isNotEmpty)
                      ..._section('Listas inteligentes', [for (final l in smart) _SmartRow(list: l)]),
                    ..._section('Tus listas', [
                      for (final p in playlists) _PlaylistRow(playlist: p),
                      if (playlists.isEmpty)
                        EmptyState(
                          icon: Icons.queue_music,
                          title: 'Aún no tienes listas',
                          message: 'Crea una o toca «Agregar a lista» en cualquier canción',
                          action: OutlinedButton.icon(
                            onPressed: () => _create(context),
                            icon: const Icon(Icons.playlist_add),
                            label: const Text('Crear una lista'),
                          ),
                        ),
                    ]),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaylistRow extends StatelessWidget {
  final Playlist playlist;
  const _PlaylistRow({required this.playlist});

  @override
  Widget build(BuildContext context) {
    final n = playlist.songs.length;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: CoverArt(
        imageUrl: playlist.coverImage,
        label: playlist.name,
        seed: playlist.id,
        size: 50,
        radius: 10,
      ),
      title: Text(playlist.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      subtitle: Text('$n ${n == 1 ? "canción" : "canciones"}',
          style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
      trailing: PopupMenuButton<String>(
        tooltip: 'Opciones',
        icon: Icon(Icons.more_vert, color: AppPalette.mutedOf(context)),
        onSelected: (v) => _onMenu(context, v),
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'rename', child: Text('Renombrar')),
          PopupMenuItem(value: 'delete', child: Text('Eliminar')),
        ],
      ),
      onTap: () => PlaylistPage.open(context, playlist.id),
    );
  }

  Future<void> _onMenu(BuildContext context, String action) async {
    final model = context.read<PlaylistsModel>();
    switch (action) {
      case 'rename':
        final name = await PlaylistDialogs.askName(context, title: 'Renombrar lista', initial: playlist.name);
        if (name != null) await model.rename(playlist.id, name);
      case 'delete':
        if (await PlaylistDialogs.confirmDelete(context, playlist)) await model.delete(playlist.id);
    }
  }
}

/// Lista calculada: se abre como cualquier lista de canciones, sin renombrar ni borrar.
class _SmartRow extends StatelessWidget {
  final SmartList list;
  const _SmartRow({required this.list});

  static IconData _icon(String id) => switch (id) {
        'most-played' => Icons.trending_up,
        'never-played' => Icons.explore_outlined,
        'recently-added' => Icons.fiber_new_outlined,
        'downloaded-unplayed' => Icons.download_done,
        SmartLists.choralId => Icons.record_voice_over_outlined,
        _ => Icons.favorite_border,
      };

  @override
  Widget build(BuildContext context) {
    final n = list.songs.length;
    final accent = Theme.of(context).colorScheme.secondary;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(color: accent.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
        child: Icon(_icon(list.id), color: accent),
      ),
      title: Text(list.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      subtitle: Text('${list.subtitle} · $n ${n == 1 ? "canción" : "canciones"}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
      trailing: Icon(Icons.auto_awesome, size: 16, color: AppPalette.mutedOf(context)),
      onTap: () => list.id == SmartLists.choralId && ChoralPrefs.groupByCanto
          ? ChoralSongsPage.open(context, title: list.title, subtitle: list.subtitle, songs: List.of(list.songs))
          : SongListPage.open(context,
              title: list.title,
              subtitle: list.subtitle,
              songs: List.of(list.songs),
              smart: true,
              plays: SongListPage.playsOf(context.read<HistoryModel>())),
    );
  }
}

/// Modo ensayo: repertorios del coro arriba de las listas.
class _RepertoiresSection extends StatelessWidget {
  const _RepertoiresSection();

  @override
  Widget build(BuildContext context) {
    final List<Repertoire> items;
    try {
      items = context.watch<RepertoiresModel>().repertoires;
    } on ProviderNotFoundException {
      return const SizedBox.shrink();
    }
    final muted = AppPalette.mutedOf(context);
    final create = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: TextButton.icon(
        icon: const Icon(Icons.library_add_outlined),
        label: const Text('Nuevo repertorio'),
        onPressed: () async {
          final model = context.read<RepertoiresModel>();
          final name = await PlaylistDialogs.askName(context, title: 'Nuevo repertorio');
          final created = name == null ? null : await model.create(name);
          if (created != null && context.mounted) RepertoirePage.open(context, created.id);
        },
      ),
    );
    // Sin repertorios no hay sección, pero este es el único sitio donde crearlos.
    if (items.isEmpty) return Align(alignment: Alignment.centerLeft, child: create);
    return ResultSection(title: 'Repertorios', children: [
      for (final r in items)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          leading: CoverArt(imageUrl: '', label: r.name, seed: r.id, size: 50, radius: 10),
          title: Text(r.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          subtitle: Text(
              '${r.songKeys.length} ${r.songKeys.length == 1 ? 'canto' : 'cantos'}'
              '${r.voice == null ? '' : ' · voz ${r.voice}'}',
              style: TextStyle(fontSize: 12, color: muted)),
          trailing: Icon(Icons.chevron_right, color: muted),
          onTap: () => RepertoirePage.open(context, r.id),
        ),
      create,
    ]);
  }
}
