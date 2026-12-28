import 'package:church_of_christ/utils/adaptive.dart';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/download_feedback.dart';
import 'package:church_of_christ/ui/widgets/playlists/playlist_dialogs.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:church_of_christ/utils/app_share.dart';
import 'package:share_plus/share_plus.dart';

/// Detalle de un repertorio: sus cantos, la voz sugerida, compartir por
/// enlace y descargar todas las voces.
class RepertoirePage extends StatelessWidget {
  final String repertoireId;

  /// Menú de compartir (tests); por defecto share_plus.
  final Future<void> Function(ShareParams params)? sharer;

  const RepertoirePage({super.key, required this.repertoireId, this.sharer});

  static Future<void> open(BuildContext context, String id) =>
      Navigator.of(context).push(SlideLeftRouteBuilder(RepertoirePage(repertoireId: id)));

  /// Voces para elegir como sugerida: las de los cantos, o las de siempre.
  static List<String> voicesOf(List<ChoralSong> songs) {
    final seen = <String>{};
    final tracks = [for (final c in songs) ...c.tracks]..sort((a, b) => a.voiceOrder.compareTo(b.voiceOrder));
    final voices = [for (final t in tracks) if (seen.add(t.voice)) t.voice];
    return voices.isEmpty ? const ['Soprano', 'Contralto', 'Tenor', 'Bajo'] : voices;
  }

  /// Pista con que se abre un canto: la de la voz sugerida si la tiene.
  static ChoralTrack? trackFor(ChoralSong song, String? voice) {
    if (voice == null) return null;
    final v = voice.toLowerCase();
    return song.tracks.where((t) => t.voice.toLowerCase() == v).firstOrNull ??
        song.tracks.where((t) => t.voice.toLowerCase().startsWith(v)).firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final r = context.select<RepertoiresModel, Repertoire?>((m) => m.byId(repertoireId));
    final catalog = context.select<HomeModel, Catalog>((h) => h.catalog);
    if (r == null) {
      return Scaffold(appBar: AppBar(), body: ReadableWidth(child: const Center(child: Text('Este repertorio ya no existe'))));
    }
    final all = ChoralSongs.group(catalog.choralSongs);
    final songs = r.songsIn(all);
    final muted = AppPalette.mutedOf(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(r.name),
        actions: [
          IconButton(tooltip: 'Compartir', icon: const Icon(Icons.share), onPressed: () => _share(context, r, songs)),
          PopupMenuButton<String>(
            tooltip: 'Opciones',
            onSelected: (v) => _onMenu(context, r, v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Renombrar')),
              PopupMenuItem(value: 'delete', child: Text('Eliminar')),
            ],
          ),
        ],
      ),
      body: ReadableWidth(child: ReorderableListView(
        padding: const EdgeInsets.only(bottom: 32),
        onReorder: (a, b) => context.read<RepertoiresModel>().moveSong(r.id, a, b),
        header: _Header(repertoire: r, songs: songs, all: all, onShare: () => _share(context, r, songs)),
        children: [
          for (final c in songs)
            ListTile(
              key: ValueKey(c.key),
              contentPadding: const EdgeInsets.fromLTRB(20, 2, 8, 2),
              leading: CoverArt(imageUrl: c.pic ?? '', label: c.title, seed: c.key, size: 44, radius: 8),
              title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${c.tracks.length} voces · ${c.tracks.map((t) => t.voice).join(', ')}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: muted)),
              trailing: IconButton(
                tooltip: 'Quitar del repertorio',
                icon: Icon(Icons.remove_circle_outline, color: muted),
                onPressed: () => context.read<RepertoiresModel>().removeSong(r.id, c.key),
              ),
              onTap: () => ChoralPracticePage.open(context, c, initial: trackFor(c, r.voice)),
            ),
        ],
      )),
    );
  }

  /// Texto con que se comparte: el enlace y la tienda.
  static String shareText(Repertoire r, Uri link) {
    final store = AppPlatform.isIOS ? Url.appStore : Url.playStore;
    return 'Te comparto el repertorio «${r.name}» de ${Url.appName}\n$link\n\n¿No tienes la app? $store';
  }

  Future<void> _share(BuildContext context, Repertoire r, List<ChoralSong> songs) async {
    final link = DeepLinks.repertoireShareUri(r, songs);
    if (link == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Agrega cantos para compartir el repertorio')));
      return;
    }
    final share = sharer ?? ((p) => AppShare.share(p));
    await share(ShareParams(subject: 'Acaplayer', text: shareText(r, link)));
  }

  Future<void> _onMenu(BuildContext context, Repertoire r, String action) async {
    final model = context.read<RepertoiresModel>();
    final nav = Navigator.of(context);
    switch (action) {
      case 'rename':
        final name = await PlaylistDialogs.askName(context, title: 'Renombrar repertorio', initial: r.name);
        if (name != null) await model.rename(r.id, name);
      case 'delete':
        await model.delete(r.id);
        if (nav.canPop()) nav.pop();
    }
  }
}

class _Header extends StatelessWidget {
  final Repertoire repertoire;
  final List<ChoralSong> songs;
  final List<ChoralSong> all;
  final VoidCallback onShare;
  const _Header({required this.repertoire, required this.songs, required this.all, required this.onShare});

  @override
  Widget build(BuildContext context) {
    final r = repertoire;
    final model = context.read<RepertoiresModel>();
    final n = songs.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('$n ${n == 1 ? 'canto' : 'cantos'} · voz sugerida: ${r.voice ?? 'ninguna'}',
            style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final v in RepertoirePage.voicesOf(songs))
            ChoiceChip(
              label: Text(v),
              selected: r.voice == v,
              onSelected: (on) => model.setVoice(r.id, on ? v : null),
            ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Agregar canto'),
            onPressed: () => _pick(context),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.download),
            label: const Text('Descargar todas las voces'),
            onPressed: songs.isEmpty ? null : () => _downloadAll(context),
          ),
          FilledButton.icon(icon: const Icon(Icons.share), label: const Text('Compartir'), onPressed: onShare),
        ]),
      ]),
    );
  }

  Future<void> _downloadAll(BuildContext context) async {
    final downloads = context.read<DownloadModel>();
    final messenger = ScaffoldMessenger.of(context);
    final pending = [for (final c in songs) ...c.songs.where((s) => !downloads.isDownload(s))];
    if (pending.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Ya tienes todas las voces descargadas')));
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text('Descargando ${pending.length} pistas')));
    final res = await downloads.downloadMany(pending);
    showDownloadResult(messenger, downloads, res, retry: () => _downloadAll(context));
  }

  Future<void> _pick(BuildContext context) async {
    final model = context.read<RepertoiresModel>();
    final options = all.where((c) => !repertoire.songKeys.contains(c.key)).toList();
    final picked = await showModalBottomSheet<ChoralSong>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.6,
          child: options.isEmpty
              ? const Center(child: Text('Ya están todos los cantos corales'))
              : ListView(children: [
                  for (final c in options)
                    ListTile(
                      title: Text(c.title),
                      subtitle: Text('${c.tracks.length} voces'),
                      onTap: () => Navigator.pop(ctx, c),
                    ),
                ]),
        ),
      ),
    );
    if (picked != null) await model.addSong(repertoire.id, picked);
  }
}
