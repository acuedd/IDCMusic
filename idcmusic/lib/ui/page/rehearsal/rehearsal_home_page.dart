import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/rehearsal_progress_model.dart';
import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/page/choral_songs_page.dart' show VoiceChip;
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_plans_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/rehearsal_tools_row.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Inicio del modo ensayo: las herramientas y los cantos con voces separadas,
/// con cuántas están descargadas y el progreso; tocar uno abre la práctica. «Planes» abre los
/// planes de ensayo.
class RehearsalHomePage extends StatefulWidget {
  const RehearsalHomePage({super.key});

  @override
  State<RehearsalHomePage> createState() => _RehearsalHomePageState();
}

class _RehearsalHomePageState extends State<RehearsalHomePage> {
  Catalog? _groupedFrom;
  List<ChoralSong> _songs = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<HomeModel>().ensureLoaded();
    });
  }

  /// Agrupa una vez por catálogo (no en cada aviso de descarga).
  List<ChoralSong> _grouped(Catalog catalog) {
    if (!identical(catalog, _groupedFrom)) {
      _groupedFrom = catalog;
      _songs = ChoralSongs.group(catalog.choralSongs);
    }
    return _songs;
  }

  /// Vuelve al modo clásico. El mensajero se toma antes: al cambiar de modo
  /// el shell quita esta página.
  void _exit(AppModeModel mode) {
    final messenger = ScaffoldMessenger.of(context);
    mode.setMode(AppMode.classic);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text('Modo ensayo desactivado'),
        // Con acción, por defecto se queda hasta que la tocan.
        persist: false,
        action: SnackBarAction(label: 'Deshacer', onPressed: () => mode.setMode(AppMode.rehearsal)),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.select<HomeModel, Catalog>((h) => h.catalog);
    final songs = _grouped(catalog);
    return Scaffold(
      backgroundColor: PageBackground.clearColorOf(context),
      body: PageBackground(
        child: Column(children: [
          GlassTitleBar(
            title: 'Ensayo',
            subtitle: songs.isEmpty
                ? null
                : '${songs.length} ${songs.length == 1 ? 'canto' : 'cantos'} con voces separadas',
            // Es una pestaña.
            showBack: false,
            actions: [
              IconButton(
                tooltip: 'Planes',
                icon: const Icon(Icons.event_note_rounded),
                onPressed: () => RehearsalPlansPage.open(context),
              ),
              if (context.read<AppModeModel?>() case final mode?)
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor: Theme.of(context).colorScheme.onSurface,
                  ),
                  onPressed: () => _exit(mode),
                  child: const Text('Salir', semanticsLabel: 'Salir del modo ensayo'),
                ),
            ],
          ),
          Expanded(child: ListView.separated(
            padding: EdgeInsets.fromLTRB(16, 12, 16, AmbientPage.bottomPadding(context)),
            // Las herramientas van delante de los cantos, y también sin ellos.
            itemCount: 1 + (songs.isEmpty ? 1 : songs.length),
            separatorBuilder: (_, i) => SizedBox(height: i == 0 ? 16 : 10),
            itemBuilder: (context, i) => i == 0
                ? const RehearsalToolsRow()
                : songs.isEmpty
                    ? const _NoSongs()
                    : _RehearsalCard(song: songs[i - 1]),
          )),
        ]),
      ),
    );
  }
}

class _NoSongs extends StatelessWidget {
  const _NoSongs();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 48),
        child: Text('Aún no hay cantos con voces separadas',
            textAlign: TextAlign.center, style: TextStyle(color: mutedOnAmbientOf(context))),
      );
}

class _RehearsalCard extends StatelessWidget {
  final ChoralSong song;
  const _RehearsalCard({required this.song});

  @override
  Widget build(BuildContext context) {
    final downloads = context.watch<DownloadModel>();
    final muted = AppPalette.mutedOf(context);
    final total = song.tracks.length;
    final have = song.songs.where(downloads.isDownload).length;
    final busy = song.songs.any(downloads.isDownloading);
    final summary = context.watch<RehearsalProgressModel?>()?.summaryOf(song.key);
    final music = context.select<SongMusicDataModel?, SongMusicData?>((m) => m?.dataFor(song.key));
    final keyAndMeter = [music?.key?.label, music?.meter?.label].nonNulls.join(' · ');
    return GlassSurface(child: InkWell(
      onTap: () => ChoralPracticePage.open(context, song),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CoverArt(imageUrl: song.pic, label: song.title, seed: song.key, size: 50, radius: 10),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              if (song.author.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(song.author, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: muted)),
              ],
              if (keyAndMeter.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(keyAndMeter, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: muted)),
              ],
              const SizedBox(height: 6),
              Wrap(spacing: 4, runSpacing: 4, children: [
                for (final t in song.tracks)
                  downloads.isDownload(t.song) ? _ReadyVoiceChip(t.voice) : VoiceChip(t.voice),
              ]),
              const SizedBox(height: 6),
              Text('$have/$total voces descargadas',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: have == total ? FontWeight.w700 : null,
                      color: have == total ? AppPalette.successOf(context) : muted)),
              if (summary != null && summary.sessions > 0) ...[
                const SizedBox(height: 2),
                Text(
                  '${summary.sessions} ${summary.sessions == 1 ? 'sesión' : 'sesiones'}'
                  '${summary.lastAt == null ? '' : ' · última: ${shortDate(summary.lastAt!)}'}',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ]),
          ),
          if (have < total)
            busy
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : IconButton(
                    tooltip: 'Descargar todas las voces',
                    icon: const Icon(Icons.download_rounded),
                    onPressed: () => downloads.downloadMany(song.songs),
                  )
          else
            Padding(padding: const EdgeInsets.only(top: 12), child: Icon(Icons.chevron_right, color: muted)),
        ]),
      ),
    ));
  }
}

/// Como [VoiceChip], para una voz que ya está en el teléfono.
class _ReadyVoiceChip extends StatelessWidget {
  final String voice;
  const _ReadyVoiceChip(this.voice);

  @override
  Widget build(BuildContext context) {
    final success = AppPalette.successOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: success.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.check_rounded, size: 12, color: success),
        const SizedBox(width: 3),
        Flexible(
          child: Text(voice,
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface)),
        ),
      ]),
    );
  }
}
