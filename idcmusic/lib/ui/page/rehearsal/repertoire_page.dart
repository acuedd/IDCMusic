import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/bottom_action_bar.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/download_feedback.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/labeled_action_button.dart';
import 'package:church_of_christ/ui/widgets/playlists/playlist_dialogs.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/app_features.dart';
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
      return AmbientPage(
        child: Column(children: [
          const GlassTitleBar(title: 'Repertorio'),
          Expanded(
            child: Center(
                child: Text('Este repertorio ya no existe', style: TextStyle(color: mutedOnAmbientOf(context)))),
          ),
        ]),
      );
    }
    final all = ChoralSongs.group(catalog.choralSongs);
    final songs = r.songsIn(all);
    return AmbientPage(
      child: ActionBarBody(
        bar: _Actions(repertoire: r, songs: songs, all: all),
        // Con un `context` de dentro, los avisos salen por encima del pie.
        child: Builder(
          builder: (context) => Column(children: [
            GlassTitleBar(
              title: r.name,
              actions: [
                IconButton(
                    tooltip: 'Compartir',
                    icon: const Icon(Icons.share),
                    onPressed: () => _share(context, r, songs)),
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
            Expanded(child: _content(r, songs)),
          ]),
        ),
      ),
    );
  }

  Widget _content(Repertoire r, List<ChoralSong> songs) {
    final header = _Header(repertoire: r, songs: songs);
    if (songs.isEmpty) {
      return Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.only(bottom: AmbientPage.bottomPadding(context)),
          children: [
            header,
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text('Agrega los cantos de este repertorio',
                  textAlign: TextAlign.center, style: TextStyle(color: mutedOnAmbientOf(context))),
            ),
          ],
        ),
      );
    }
    // La cabecera se va con el desplazamiento y el panel ocupa el resto.
    return NestedScrollView(
      headerSliverBuilder: (_, __) => [SliverToBoxAdapter(child: header)],
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: GlassSurface(
          blur: false,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          child: Builder(
            builder: (context) => ReorderableListView.builder(
              primary: true,
              padding: EdgeInsets.only(top: 6, bottom: AmbientPage.bottomPadding(context)),
              itemCount: songs.length,
              onReorder: (a, b) => context.read<RepertoiresModel>().moveSong(r.id, a, b),
              itemBuilder: (context, i) =>
                  _SongRow(key: ValueKey(songs[i].key), repertoire: r, song: songs[i], number: i + 1),
            ),
          ),
        ),
      ),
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
        if (!await _confirmDelete(context, r)) return;
        await model.delete(r.id);
        if (nav.canPop()) nav.pop();
    }
  }

  Future<bool> _confirmDelete(BuildContext context, Repertoire r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar el repertorio?'),
        content: Text('Se borra «${r.name}» con su lista de cantos.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Eliminar')),
        ],
      ),
    );
    return ok == true;
  }
}

/// Nombre, cuántos cantos y con qué voz se abren.
class _Header extends StatelessWidget {
  final Repertoire repertoire;
  final List<ChoralSong> songs;
  const _Header({required this.repertoire, required this.songs});

  @override
  Widget build(BuildContext context) {
    final r = repertoire;
    final n = songs.length;
    final accent = Theme.of(context).colorScheme.secondary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [accent, Color.lerp(accent, const Color(0xFF6A2D78), 0.6)!],
              ),
            ),
            child: const Icon(Icons.library_music_rounded, size: 40, color: AppPalette.bg),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 22, height: 1.2, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('$n ${n == 1 ? 'canto' : 'cantos'} · voz sugerida: ${r.voice ?? 'ninguna'}',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: mutedOnAmbientOf(context))),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final v in RepertoirePage.voicesOf(songs))
            ChoiceChip(
              label: Text(v),
              selected: r.voice == v,
              onSelected: (on) => context.read<RepertoiresModel>().setVoice(r.id, on ? v : null),
            ),
        ]),
      ]),
    );
  }
}

class _SongRow extends StatelessWidget {
  final Repertoire repertoire;
  final ChoralSong song;
  final int number;
  const _SongRow({super.key, required this.repertoire, required this.song, required this.number});

  /// «T», «T2», «Bar»: Barítono no puede ir con la «B» de Bajo.
  static String _short(ChoralTrack t) =>
      (t.voiceGroup == VoiceGroup.baritono ? 'Bar' : t.voice.characters.first.toUpperCase()) +
      (t.voiceNumber > 0 ? '${t.voiceNumber}' : '');

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    final n = song.tracks.length;
    final count = '$n ${n == 1 ? 'voz' : 'voces'}';
    final ready = context.watch<DownloadModel>().pendingCount(song.songs) == 0;
    return InkWell(
      onTap: () => ChoralPracticePage.open(context, song, initial: RepertoirePage.trackFor(song, repertoire.voice)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 2, 8),
        child: Row(children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 22),
            child: Text('$number',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: muted)),
          ),
          const SizedBox(width: 8),
          CoverArt(imageUrl: song.pic ?? '', label: song.title, seed: song.key, size: 44, radius: 12),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              Text('$count · ${song.tracks.map(_short).join(' ')}',
                  semanticsLabel: '$count: ${song.tracks.map((t) => t.voice).join(', ')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: muted)),
            ]),
          ),
          if (AppFeatures.downloads && ready)
            Icon(Icons.download_done_rounded,
                size: 20, color: AppPalette.successOf(context), semanticLabel: 'Descargado'),
          IconButton(
            tooltip: 'Quitar ${song.title} del repertorio',
            icon: Icon(Icons.close_rounded, size: 20, color: muted),
            onPressed: () => context.read<RepertoiresModel>().removeSong(repertoire.id, song.key),
          ),
        ]),
      ),
    );
  }
}

/// El pie: agregar cantos y descargar las voces que falten.
class _Actions extends StatelessWidget {
  final Repertoire repertoire;
  final List<ChoralSong> songs;
  final List<ChoralSong> all;
  const _Actions({required this.repertoire, required this.songs, required this.all});

  @override
  Widget build(BuildContext context) {
    final alone = songs.isEmpty || !AppFeatures.downloads;
    final add = LabeledActionButton(
        icon: Icons.add, label: 'Agregar canto', filled: alone, onPressed: () => _pick(context));
    if (alone) return BottomActionBar(primary: add);
    final downloads = context.watch<DownloadModel>();
    final voices = [for (final c in songs) ...c.songs];
    return BottomActionBar(
      secondary: add,
      primary: downloads.pendingCount(voices) == 0
          ? const _AllDownloaded()
          : LabeledActionButton(
              icon: Icons.download_rounded,
              label: 'Descargar voces',
              filled: true,
              onPressed: voices.any(downloads.isDownloading) ? null : () => _downloadAll(context),
            ),
    );
  }

  Future<void> _downloadAll(BuildContext context) async {
    final downloads = context.read<DownloadModel>();
    final messenger = ScaffoldMessenger.of(context);
    final pending = [for (final c in songs) ...c.songs.where((s) => !downloads.isDownload(s))];
    messenger.showSnackBar(SnackBar(content: Text('Descargando ${pending.length} pistas')));
    final res = await downloads.downloadMany(pending);
    showDownloadResult(messenger, downloads, res, retry: () => _downloadAll(context));
  }

  Future<void> _pick(BuildContext context) async {
    final model = context.read<RepertoiresModel>();
    final options = all.where((c) => !repertoire.songKeys.contains(c.key)).toList();
    final picked = await showGlassSheet<ChoralSong>(
      context,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.6,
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
    );
    if (picked != null) await model.addSong(repertoire.id, picked);
  }
}

class _AllDownloaded extends StatelessWidget {
  const _AllDownloaded();

  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.check_circle_rounded, size: 18, color: AppPalette.successOf(context)),
        const SizedBox(width: 6),
        const Flexible(
          child: Text('Voces descargadas',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ),
      ]);
}
