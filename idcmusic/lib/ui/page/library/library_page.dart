import 'package:church_of_christ/utils/downloads_flag.dart';
import 'dart:io';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/provider/view_state_widget.dart';
import 'package:church_of_christ/ui/page/library/library_tabs.dart';
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/skeleton.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/text_scale.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:church_of_christ/model/download_model.dart';

/// Biblioteca: álbumes, artistas, canciones, descargas y archivos locales en
/// un solo lugar. Descargadas (3) y Locales (4) solo existen en Android.
class LibraryPage extends StatefulWidget {
  final int initialTab;
  final bool showBack;
  const LibraryPage({super.key, this.initialTab = 0, this.showBack = true});

  static void open(BuildContext context, {int initialTab = 0}) {
    Navigator.push(context, SlideLeftRouteBuilder(LibraryPage(initialTab: initialTab)));
  }

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final bool _hasDownloads = kDownloadsEnabled;
  final bool _hasLocals = !Platform.isIOS;

  int get _tabCount => 3 + (_hasDownloads ? 1 : 0) + (_hasLocals ? 1 : 0);

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: _tabCount,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, _tabCount - 1),
    );
    _tabs.addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<HomeModel>().ensureLoaded();
    });
  }

  // Las pestañas se mantienen vivas al cambiar, así que un buscador podría
  // quedarse con el foco desde otra pestaña y reabrir el teclado al cerrarse
  // un diálogo (por ejemplo «Eliminar descargas»). Al cambiar, se suelta.
  void _onTabChanged() {
    if (_tabs.indexIsChanging) FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    super.dispose();
  }

  // Con la fuente del sistema agrandada el contador se omite: así caben
  // más pestañas a la vista y la fila no parece recortada.
  Widget _label(String text, int n) => Tab(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(text),
          if (!isLargeText(context)) ...[
            const SizedBox(width: 4),
            Text('$n', style: TextStyle(fontSize: 11, color: AppPalette.mutedOf(context))),
          ],
        ]),
      );

  Widget _statsButton(BuildContext context) => IconButton(
        tooltip: 'Estadísticas de escucha',
        icon: Icon(Icons.insights_outlined, color: AppPalette.mutedOf(context)),
        onPressed: () => StatsPage.open(context),
      );

  /// La pestaña sigue viva fuera de la vista: ahí se pausan sus animaciones.
  Widget _live(int index, Widget child) => AnimatedBuilder(
        animation: _tabs.animation!,
        child: child,
        builder: (_, child) => TickerMode(enabled: (_tabs.animation!.value - index).abs() < 1, child: child!),
      );

  @override
  Widget build(BuildContext context) {
    final home = context.watch<HomeModel>();
    final songModel = context.watch<SongModel>();
    final downloads = context.watch<DownloadModel>();
    final locals = context.watch<LocalSongsModel>();
    final catalog = home.catalog;
    final accent = Theme.of(context).colorScheme.secondary;

    Widget guarded(Widget Function(Catalog) builder) {
      if (home.busy && !home.hasData) return const SongListSkeleton();
      if (home.error && !home.hasData && home.viewStateError != null) {
        return ViewStateErrorWidget(error: home.viewStateError!, onPressed: home.initData);
      }
      return builder(catalog);
    }

    return Scaffold(
      bottomNavigationBar: songModel.hasSongs && !ShellScope.hostsPlayer(context) ? BottomAppBar(child: PlayerWidget(songModel)) : null,
      body: SafeArea(
        child: Column(children: [
          if (widget.showBack)
            AppBarCarrousel(title: 'Biblioteca', trailing: _statsButton(context))
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 4),
              child: Row(children: [
                Expanded(child: Text('Biblioteca', style: GetTextStyle.XL(context))),
                _statsButton(context),
              ]),
            ),
          TabBar(
            controller: _tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            indicatorColor: accent,
            labelColor: accent,
            tabs: [
              _label('Álbumes', catalog.collections.length),
              _label('Artistas', catalog.artistsWithSongs.length),
              _label('Canciones', catalog.songs.length),
              if (_hasDownloads) _label('Descargadas', downloads.downloadSong.length),
              if (_hasLocals) _label('Locales', locals.songs.length),
            ],
          ),
          Expanded(
            child: TabBarView(controller: _tabs, children: [
              guarded((c) => AlbumsTab(catalog: c)),
              guarded((c) => ArtistsTab(catalog: c)),
              guarded((c) => SongsTab(catalog: c)),
              if (_hasDownloads) _live(3, const DownloadsTab()),
              if (_hasLocals) _live(_hasDownloads ? 4 : 3, const LocalTab()),
            ]),
          ),
        ]),
      ),
    );
  }
}
