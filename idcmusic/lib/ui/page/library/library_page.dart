import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/downloads_flag.dart';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/provider/view_state_widget.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/page/library/library_tabs.dart';
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/empty_state.dart';
import 'package:church_of_christ/ui/widgets/skeleton.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/text_scale.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:church_of_christ/model/download_model.dart';

/// «3 canciones · 1 descargada» o, con [albums], «2 álbumes · 3 canciones». Sin
/// [downloaded] (plataformas sin descargas) solo las canciones.
String libraryCounts({required int songs, int? downloaded, int? albums}) {
  final songsText = _count(songs, 'canción', 'canciones');
  if (albums != null) return '${_count(albums, 'álbum', 'álbumes')} · $songsText';
  if (downloaded == null) return songsText;
  return '$songsText · ${_count(downloaded, 'descargada', 'descargadas')}';
}

String _count(int n, String one, String many) {
  final digits = '$n'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');
  return '$digits ${n == 1 ? one : many}';
}

/// Lo que muestra el panel de detalle de Biblioteca en ventanas anchas.
sealed class _LibrarySelection {
  const _LibrarySelection();
}

class _AlbumSel extends _LibrarySelection {
  final Collection album;
  const _AlbumSel(this.album);
}

class _ArtistSel extends _LibrarySelection {
  final String name;
  const _ArtistSel(this.name);
}

/// Biblioteca: álbumes, artistas, canciones, descargas y archivos locales en
/// un solo lugar. Descargadas (3) y Locales (4) solo existen en Android.
/// En ventanas anchas, álbumes y artistas se abren en un panel al lado.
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
  final bool _hasLocals = AppFeatures.localSongs;

  /// Detalle abierto al lado de la lista; solo en ventanas anchas.
  _LibrarySelection? _selected;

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

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (windowClassFor(context) != WindowClass.expanded) _selected = null;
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
        tooltip: 'Estadísticas',
        icon: Icon(Icons.insights_outlined, color: mutedOnAmbientOf(context)),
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
    final downloads = context.select<DownloadModel, int>((m) => m.downloadSong.length);
    final locals = context.select<LocalSongsModel, int>((m) => m.songs.length);
    final catalog = home.catalog;
    final accent = Theme.of(context).colorScheme.secondary;
    final split = windowClassFor(context) == WindowClass.expanded;
    final selected = _selected;

    void select(_LibrarySelection value) => setState(() => _selected = value);

    Widget guarded(Widget Function(Catalog) builder) {
      if (home.busy && !home.hasData) return const SongListSkeleton();
      if (home.error && !home.hasData && home.viewStateError != null) {
        return SafeArea(top: false, child: ViewStateErrorWidget(error: home.viewStateError!, onPressed: home.initData));
      }
      return builder(catalog);
    }

    return AmbientPage(
      // Dentro del shell el ancho lo decide él; encima, usa toda la ventana.
      maxWidth: double.infinity,
      child: SafeArea(
        bottom: false,
        child: Column(children: [
          if (widget.showBack) ...[
            AppBarCarrousel(title: 'Biblioteca', trailing: _statsButton(context)),
            const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: _Counts()),
          ] else
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Biblioteca', style: GetTextStyle.XL(context)),
                    const SizedBox(height: 2),
                    const _Counts(),
                  ]),
                ),
                _statsButton(context),
              ]),
            ),
          Expanded(
            // La lista ocupa el mismo lugar del árbol con y sin panel: así
            // conserva pestaña, orden y desplazamiento al girar.
            child: Row(children: [
              Expanded(
                flex: 5,
                child: Column(children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: GlassSurface(
                      blur: false,
                      child: TabBar(
                        controller: _tabs,
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        indicatorColor: accent,
                        labelColor: accent,
                        tabs: [
                          _label('Álbumes', catalog.collections.length),
                          _label('Artistas', catalog.artistsWithSongs.length),
                          _label('Canciones', catalog.songs.length),
                          if (_hasDownloads) _label('Descargadas', downloads),
                          if (_hasLocals) _label('Locales', locals),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: TabBarView(controller: _tabs, children: [
                      guarded((c) => AlbumsTab(
                            catalog: c,
                            onOpen: split ? (album) => select(_AlbumSel(album)) : null,
                            selected: selected is _AlbumSel ? selected.album : null,
                          )),
                      guarded((c) => ArtistsTab(
                            catalog: c,
                            onOpen: split ? (name) => select(_ArtistSel(name)) : null,
                            selectedName: selected is _ArtistSel ? selected.name : null,
                          )),
                      guarded((c) => SongsTab(catalog: c)),
                      if (_hasDownloads) _live(3, const DownloadsTab()),
                      if (_hasLocals) _live(_hasDownloads ? 4 : 3, const LocalTab()),
                    ]),
                  ),
                ]),
              ),
              if (split) ...[
                // Con Vidrio separa el propio borde del panel.
                VerticalDivider(width: 1, color: isGlass(context) ? Colors.transparent : null),
                Expanded(flex: 6, child: _DetailPane(selected)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Cifras bajo el título. Aparte y con lecturas acotadas al número, para no
/// redibujarse con el avance de cada descarga.
class _Counts extends StatelessWidget {
  const _Counts();

  @override
  Widget build(BuildContext context) {
    final songs = context.select<HomeModel, int>((m) => m.catalog.songs.length);
    final albums = context.select<HomeModel, int>((m) => m.catalog.collections.length);
    final downloaded = context.select<DownloadModel, int>((m) => m.downloadSong.length);
    return Text(
      libraryCounts(
        songs: songs,
        downloaded: AppFeatures.downloads ? downloaded : null,
        albums: windowClassFor(context) == WindowClass.expanded ? albums : null,
      ),
      style: TextStyle(fontSize: 13, color: mutedOnAmbientOf(context)),
    );
  }
}

class _DetailPane extends StatelessWidget {
  final _LibrarySelection? selection;
  const _DetailPane(this.selection);

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + MediaQuery.paddingOf(context).bottom),
        child: SizedBox.expand(
          child: GlassSurface(
            layer: GlassLayer.raised,
            blur: false,
            // El panel ya acaba por encima del mini reproductor: la página de
            // dentro no debe volver a apartarse.
            child: MediaQuery.removePadding(context: context, removeBottom: true, child: _content()),
          ),
        ),
      );

  Widget _content() => switch (selection) {
        null => const EmptyState(icon: Icons.library_music_outlined, title: 'Elige un álbum o artista'),
        // La clave rehace la página al cambiar: carga sus canciones una sola vez.
        _AlbumSel(:final album) => AlbumsPage(album, key: ValueKey(('álbum', album.id)), embedded: true),
        _ArtistSel(:final name) => ArtistDetailPage(key: ValueKey(('artista', name)), artistName: name, embedded: true),
      };
}
