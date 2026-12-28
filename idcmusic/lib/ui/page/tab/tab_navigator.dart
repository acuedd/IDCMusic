import 'package:church_of_christ/utils/adaptive.dart';
import 'dart:async';

import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/ui/page/playlists/playlist_page.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/page/devotional_page.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/provider/provider_widget.dart';
import 'package:church_of_christ/provider/view_state.dart';
import 'package:church_of_christ/ui/page/library/library_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/rehearsal_home_page.dart';
import 'package:church_of_christ/ui/page/search_page.dart';
import 'package:church_of_christ/ui/page/tab/favorite_page.dart';
import 'package:church_of_christ/ui/page/tab/home_page.dart';
import 'package:church_of_christ/ui/page/tab/playlists_page.dart';
import 'package:church_of_christ/ui/page/tab/repertoire_import.dart';
import 'package:church_of_christ/ui/page/tab/settings_page.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/platforms_notice.dart';
import 'package:church_of_christ/ui/widgets/tab_switcher.dart';
import 'package:church_of_christ/ui/widgets/update_banner.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:provider/provider.dart';

/// Icono, icono activo y etiqueta de una pestaña.
typedef _Destination = ({IconData icon, IconData active, String label});

class Tabnavigator extends StatefulWidget {
  const Tabnavigator({super.key});

  /// Avisa de cada build del shell, para probar qué lo redibuja.
  @visibleForTesting
  static VoidCallback? debugOnBuild;

  @override
  _TabNavigatorState createState() => _TabNavigatorState();
}

class _TabNavigatorState extends State<Tabnavigator> {
  final _pageController = PageController();
  int _selectedIndex = 0;
  StreamSubscription<String>? _noticeSub;
  DeepLinkHandler? _deepLinks;

  // Una sola instancia por shell; se leen los modelos sin escucharlos para que
  // el avance de una descarga no redibuje las pestañas.
  late final FavoriteListModel _favList;
  late final DownloadListModel _dlList;

  @override
  void initState() {
    super.initState();
    _favList = FavoriteListModel(favoriteModel: context.read<FavoriteModel>());
    _dlList = DownloadListModel(downloadModel: context.read<DownloadModel>());
    // Avisos del reproductor (pista rota saltada, temporizador) como snackbar
    // en la raíz, visibles desde cualquier pestaña.
    _noticeSub = context.read<SongModel>().notices.listen((msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
            SnackBar(content: Text(msg), duration: const Duration(seconds: 4)));
    });
    _deepLinks = context.read<DeepLinkHandler>();
    _deepLinks!.attach(_onDeepLink);
    _daily = context.read<DailyMessageModel?>();
    _daily?.attachOpenHandler(_openDailySong);
  }

  DailyMessageModel? _daily;

  /// Al tocar la notificación del mensaje del día: se abre su devocional y la
  /// canción sugerida ese día va al reproductor (si el catálogo la tiene).
  Future<void> _openDailySong(DateTime day) async {
    // En frío esto llega desde initState: no se puede navegar en ese frame.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    unawaited(DevotionalPage.open(context, day: day));
    final home = await _readyCatalog();
    if (!mounted) return;
    final song = songFor(messageFor(day), home.catalog.songs, day);
    if (song == null) return;
    await _openSharedSong('${song.songid}');
  }

  Future<void> _onDeepLink(DeepLinkTarget target) => switch (target) {
        SongLink(:final songId) => _openSharedSong(songId),
        PlaylistLink() => _importSharedPlaylist(target),
        RepertoireLink() => importRepertoire(context, target,
            readyCatalog: _readyCatalog, waitForRefresh: _waitForRefresh, toast: _toast),
      };

  /// Catálogo listo para resolver enlaces (espera la carga inicial).
  Future<HomeModel> _readyCatalog() async {
    final home = context.read<HomeModel>();
    await home.ensureLoaded();
    // ensureLoaded no espera si otra pantalla ya inició la carga.
    if (!home.hasData) await _waitForCatalog(home);
    return home;
  }

  void _toast(String msg, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        action: action,
        duration: const Duration(seconds: 4),
      ));
  }

  /// Una lista compartida: se resuelven sus canciones en el catálogo (en el
  /// orden del enlace, omitiendo las que no existen) y se ofrece importarla.
  Future<void> _importSharedPlaylist(PlaylistLink link) async {
    final home = await _readyCatalog();
    if (!mounted) return;
    var songs = DeepLinks.songsFor(home.catalog, link.songIds);
    if (songs.length < link.songIds.length && home.fromCache) {
      await _waitForRefresh(home);
      if (!mounted) return;
      songs = DeepLinks.songsFor(home.catalog, link.songIds);
    }
    if (songs.isEmpty) {
      _toast('No se encontró ninguna canción de esta lista');
      return;
    }
    final n = songs.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Importar lista «${link.name}» ($n ${n == 1 ? 'canción' : 'canciones'})'),
        content: songs.length < link.songIds.length
            ? Text('${link.songIds.length - n} de las canciones del enlace ya no están en el catálogo.')
            : null,
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Importar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final playlists = context.read<PlaylistsModel>();
    if (!playlists.isLoaded) await playlists.load();
    final created = await playlists.createUnique(link.name, songs: songs);
    if (!mounted || created == null) return;
    _toast('Lista «${created.name}» importada',
        action: SnackBarAction(
          label: 'Abrir',
          onPressed: () {
            if (mounted) PlaylistPage.open(context, created.id);
          },
        ));
  }

  /// Una canción compartida (`https://acaplayer.info/s/<id>`): se busca en el
  /// catálogo, se pone su colección en cola y se abre el reproductor.
  Future<void> _openSharedSong(String songId) async {
    final home = await _readyCatalog();
    if (!mounted) return;
    // Una pista Vox Estudio no entra al reproductor normal: modo práctica.
    final choral = DeepLinks.choralFor(home.catalog, songId);
    if (choral != null) {
      ChoralPracticePage.open(context, choral.song, initial: choral.track);
      return;
    }
    var target = DeepLinks.queueFor(home.catalog, songId);
    if (target == null && home.fromCache) {
      // El catálogo en pantalla es la copia guardada; la canción puede estar
      // en el refresco de red que ya está en marcha.
      await _waitForRefresh(home);
      if (!mounted) return;
      target = DeepLinks.queueFor(home.catalog, songId);
    }
    if (target == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('No encontramos esa canción en el catálogo.'),
          duration: Duration(seconds: 4),
        ));
      return;
    }
    final songModel = context.read<SongModel>();
    songModel.setSongs(target.queue, context);
    songModel.setCurrentIndex(target.index);
    // PlayPage con nowPlay abre la cola en la pista actual (igual que al tocar
    // una canción de una lista); abrirla aquí también la interrumpiría.
    Navigator.of(context)
        .push(SlideUpRouteBuilder(const PlayPage(nowPlay: true)));
  }

  /// Espera a que el catálogo tenga datos o a que la carga acabe sin ellos
  /// (error o vacío), con tope de 20 s.
  Future<void> _waitForCatalog(HomeModel home) {
    final done = Completer<void>();
    void check() {
      if (done.isCompleted) return;
      final finished = home.viewState == ViewState.error ||
          home.viewState == ViewState.empty;
      if (home.hasData || finished) done.complete();
    }

    home.addListener(check);
    check();
    return done.future
        .timeout(const Duration(seconds: 20), onTimeout: () {})
        .whenComplete(() => home.removeListener(check));
  }

  /// Espera a que termine el refresco de red del catálogo (deja de ser copia
  /// o queda marcado sin conexión), con tope de 15 s.
  Future<void> _waitForRefresh(HomeModel home) {
    final done = Completer<void>();
    void check() {
      if (done.isCompleted) return;
      if (!home.fromCache || home.offline || home.viewState == ViewState.error) {
        done.complete();
      }
    }

    home.addListener(check);
    check();
    return done.future
        .timeout(const Duration(seconds: 15), onTimeout: () {})
        .whenComplete(() => home.removeListener(check));
  }

  @override
  void dispose() {
    _deepLinks?.detach();
    _daily?.detachOpenHandler();
    _noticeSub?.cancel();
    _pageController.dispose();
    _favList.dispose();
    _dlList.dispose();
    super.dispose();
  }

  /// La primera pestaña depende del modo: Inicio o Ensayo.
  static List<Widget> _pagesFor(AppMode mode) => <Widget>[
        mode == AppMode.rehearsal ? const RehearsalHomePage() : const HomePage(),
        const LibraryPage(showBack: false),
        const FavoritePage(),
        const PlaylistsPage(),
        const SettingsPage(),
      ];

  static List<_Destination> _destinations(AppMode mode) => [
        mode == AppMode.rehearsal
            ? (icon: Icons.mic_none, active: Icons.mic, label: 'Ensayo')
            : (icon: Icons.home_outlined, active: Icons.home, label: 'Inicio'),
        (icon: Icons.library_music_outlined, active: Icons.library_music, label: 'Biblioteca'),
        (icon: Icons.favorite, active: Icons.favorite, label: 'Favoritas'),
        (icon: Icons.queue_music, active: Icons.queue_music, label: 'Listas'),
        (icon: Icons.settings, active: Icons.settings, label: 'General'),
      ];

  @override
  Widget build(BuildContext context) {
    Tabnavigator.debugOnBuild?.call();
    final mode = AppModeModel.watchMode(context);
    final pages = _pagesFor(mode);
    final destinations = _destinations(mode);
    final wc = windowClassFor(context);
    final compact = wc == WindowClass.compact;
    final playerHere = !compact && context.select<SongModel, bool>((m) => m.hasSongs);

    // «Atrás» en una pestaña distinta de Inicio vuelve a Inicio; desde
    // Inicio sale de la app sin preguntar (la navegación por gestos de
    // Android hace innecesario el doble toque).
    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pageController.jumpToPage(0);
      },
      child: Scaffold(
        // El PageView ocupa el mismo lugar del árbol en los tres anchos: al
        // girar o entrar en Split View conserva la pestaña y su estado.
        body: Row(
          children: [
            if (!compact) ...[
              _rail(context, wc, destinations),
              VerticalDivider(width: 1, thickness: 1, color: _dividerColor(context)),
            ],
            Expanded(
              key: const ValueKey('tabs'),
              child: Column(
                children: [
                  Expanded(
                    child: ShellScope(
                      hostsMiniPlayer: !compact,
                      child: _tabs(pages, besideRail: !compact, abovePlayer: playerHere),
                    ),
                  ),
                  if (AppPlatform.isWeb) const UpdateBanner(),
                  if (playerHere) BottomAppBar(child: PlayerWidget(context.read<SongModel>())),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: compact ? _bottomBar(context, destinations) : null,
      ),
    );
  }

  /// Las pestañas. El riel y el mini reproductor del shell ya respetan los
  /// márgenes del sistema a su lado, así que las páginas no los repiten.
  Widget _tabs(List<Widget> pages, {required bool besideRail, required bool abovePlayer}) =>
      ProviderWidget2<FavoriteListModel, DownloadListModel>(
          onModelReady: (favoriteListModel, downloadListModel) async {
            await favoriteListModel.initData();
            await downloadListModel.initData();
          },
          model1: _favList,
          model2: _dlList,
          builder: (context, model1, model2, child) {
            return MediaQuery.removePadding(
              context: context,
              removeLeft: besideRail,
              removeBottom: abovePlayer,
              child: TabSwitcher(
                onGoTo: _pageController.jumpToPage,
                child: PageView.builder(
                  // Las pestañas siguen vivas al salir de ellas: sin esto, sus
                  // animaciones en bucle seguirían gastando batería sin verse.
                  itemBuilder: (ctx, index) => TickerMode(enabled: index == _selectedIndex, child: ReadableWidth(maxWidth: index <= 1 ? 1100 : kMaxContentWidth, child: pages[index])),
                  itemCount: pages.length,
                  controller: _pageController,
                  physics: NeverScrollableScrollPhysics(),
                  onPageChanged: (index) {
                    setState(() {
                      _selectedIndex = index;
                    });
                  },
                ),
              ),
            );
          });

  static Color _navColor(BuildContext context) =>
      AppPalette.isDark(context) ? AppPalette.nav : AppPalette.surfaceLight;

  static Color _dividerColor(BuildContext context) =>
      AppPalette.isDark(context) ? AppPalette.divider : AppPalette.dividerLight;

  static Color _selectedColor(BuildContext context) =>
      AppPalette.isDark(context) ? AppPalette.text : Theme.of(context).colorScheme.secondary;

  /// Teléfono: barra inferior.
  Widget _bottomBar(BuildContext context, List<_Destination> destinations) => Container(
        padding: const EdgeInsets.only(top: 6.0, bottom: 2.0),
        decoration: BoxDecoration(
          color: _navColor(context),
          border: Border(top: BorderSide(color: _dividerColor(context))),
        ),
        child: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: _selectedIndex,
          backgroundColor: Colors.transparent,
          elevation: 0,
          selectedItemColor: _selectedColor(context),
          unselectedItemColor: AppPalette.mutedOf(context),
          selectedFontSize: 12,
          unselectedFontSize: 12,
          onTap: _pageController.jumpToPage,
          items: [
            for (final d in destinations)
              BottomNavigationBarItem(icon: Icon(d.icon, size: 25.0), activeIcon: _Pill(d.active), label: d.label),
          ],
        ),
      );

  /// Tableta: riel de iconos ([WindowClass.medium]) o barra lateral con
  /// textos ([WindowClass.expanded]).
  Widget _rail(BuildContext context, WindowClass wc, List<_Destination> destinations) {
    final extended = wc == WindowClass.expanded;
    final muted = AppPalette.mutedOf(context);
    // Parte del tema: el riel no hereda la fuente de la app por sí solo.
    final label = Theme.of(context)
        .textTheme
        .bodyMedium!
        .copyWith(fontSize: extended ? 15 : 12, fontWeight: FontWeight.w600);
    return NavigationRail(
      selectedIndex: _selectedIndex,
      onDestinationSelected: _pageController.jumpToPage,
      extended: extended,
      minWidth: extended ? 72 : 88,
      minExtendedWidth: _sidebarWidth,
      labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
      // En ventanas bajas o con letra grande, los destinos se desplazan.
      scrollable: true,
      backgroundColor: _navColor(context),
      // El destino activo lleva la misma píldora que la barra inferior.
      useIndicator: false,
      unselectedIconTheme: IconThemeData(color: muted, opacity: 1, size: 25),
      selectedLabelTextStyle: label.copyWith(color: _selectedColor(context)),
      unselectedLabelTextStyle: label.copyWith(color: muted),
      leading: extended ? _sidebarHeader(context) : _railSearch(context),
      // Solo pinta algo en la web: en qué plataformas hay app.
      trailing: PlatformsNotice(
        style: extended ? PlatformsNoticeStyle.sidebar : PlatformsNoticeStyle.rail,
        width: _sidebarWidth,
      ),
      destinations: [
        for (final d in destinations)
          NavigationRailDestination(icon: Icon(d.icon), selectedIcon: _Pill(d.active), label: Text(d.label)),
      ],
    );
  }

  static const double _sidebarWidth = 240;

  void _openSearch() => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchPage()));

  Widget _railSearch(BuildContext context) => IconButton(
        tooltip: 'Buscar',
        icon: const Icon(Icons.search),
        iconSize: 26,
        color: AppPalette.mutedOf(context),
        onPressed: _openSearch,
      );

  Widget _sidebarHeader(BuildContext context) => SizedBox(
        width: _sidebarWidth,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text('Acaplayer', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: _openSearch,
                style: TextButton.styleFrom(
                  alignment: AlignmentDirectional.centerStart,
                  minimumSize: const Size.fromHeight(46),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: const StadiumBorder(),
                  foregroundColor: AppPalette.mutedOf(context),
                  backgroundColor:
                      Theme.of(context).colorScheme.secondary.withAlpha(AppPalette.isDark(context) ? 56 : 50),
                  textStyle: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14),
                ),
                icon: const Icon(Icons.search, size: 22),
                label: const Text('Buscar'),
              ),
            ],
          ),
        ),
      );
}

/// Icono activo con "píldora" de acento, como en el mockup.
class _Pill extends StatelessWidget {
  final IconData icon;
  const _Pill(this.icon);

  @override
  Widget build(BuildContext context) {
    final dark = AppPalette.isDark(context);
    return Container(
      width: 56,
      height: 30,
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: dark
            ? AppPalette.accent.withAlpha(115)
            : Theme.of(context).colorScheme.secondary.withAlpha(36),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Icon(icon,
          size: 22,
          color:
              dark ? AppPalette.text : Theme.of(context).colorScheme.secondary),
    );
  }
}
