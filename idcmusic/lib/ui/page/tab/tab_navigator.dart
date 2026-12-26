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
import 'package:church_of_christ/ui/page/tab/favorite_page.dart';
import 'package:church_of_christ/ui/page/tab/home_page.dart';
import 'package:church_of_christ/ui/page/tab/playlists_page.dart';
import 'package:church_of_christ/ui/page/tab/repertoire_import.dart';
import 'package:church_of_christ/ui/page/tab/settings_page.dart';
import 'package:church_of_christ/ui/widgets/tab_switcher.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:provider/provider.dart';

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

  @override
  Widget build(BuildContext context) {
    Tabnavigator.debugOnBuild?.call();
    final mode = AppModeModel.watchMode(context);
    final pages = _pagesFor(mode);
    final rehearsal = mode == AppMode.rehearsal;

    // «Atrás» en una pestaña distinta de Inicio vuelve a Inicio; desde
    // Inicio sale de la app sin preguntar (la navegación por gestos de
    // Android hace innecesario el doble toque).
    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pageController.jumpToPage(0);
      },
      child: Scaffold(
        body: ProviderWidget2<FavoriteListModel, DownloadListModel>(
            onModelReady: (favoriteListModel, downloadListModel) async {
              await favoriteListModel.initData();
              await downloadListModel.initData();
            },
            model1: _favList,
            model2: _dlList,
            builder: (context, model1, model2, child) {
              return TabSwitcher(
                onGoTo: _pageController.jumpToPage,
                child: PageView.builder(
                  // Las pestañas siguen vivas al salir de ellas: sin esto, sus
                  // animaciones en bucle seguirían gastando batería sin verse.
                  itemBuilder: (ctx, index) => TickerMode(enabled: index == _selectedIndex, child: ReadableWidth(maxWidth: index == 1 ? 1100 : kMaxContentWidth, child: pages[index])),
                  itemCount: pages.length,
                  controller: _pageController,
                  physics: NeverScrollableScrollPhysics(),
                  onPageChanged: (index) {
                    setState(() {
                      _selectedIndex = index;
                    });
                  },
                ),
              );
            }),
        bottomNavigationBar: Container(
          padding: const EdgeInsets.only(top: 6.0, bottom: 2.0),
          decoration: BoxDecoration(
            color: AppPalette.isDark(context)
                ? AppPalette.nav
                : AppPalette.surfaceLight,
            border: Border(
                top: BorderSide(
                    color: AppPalette.isDark(context)
                        ? AppPalette.divider
                        : AppPalette.dividerLight)),
          ),
          child: BottomNavigationBar(
            type: BottomNavigationBarType.fixed,
            currentIndex: _selectedIndex,
            backgroundColor: Colors.transparent,
            elevation: 0,
            selectedItemColor: AppPalette.isDark(context)
                ? AppPalette.text
                : Theme.of(context).colorScheme.secondary,
            unselectedItemColor: AppPalette.isDark(context)
                ? AppPalette.muted
                : AppPalette.mutedOf(context),
            selectedFontSize: 12,
            unselectedFontSize: 12,
            onTap: (int index) {
              _pageController.jumpToPage(index);
            },
            items: <BottomNavigationBarItem>[
              BottomNavigationBarItem(
                icon: Icon(rehearsal ? Icons.mic_none : Icons.home_outlined, size: 25.0),
                activeIcon: _Pill(rehearsal ? Icons.mic : Icons.home),
                label: rehearsal ? "Ensayo" : "Inicio",
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.library_music_outlined, size: 25.0),
                activeIcon: _Pill(Icons.library_music),
                label: "Biblioteca",
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.favorite, size: 25.0),
                activeIcon: _Pill(Icons.favorite),
                label: "Favoritas",
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.queue_music, size: 25.0),
                activeIcon: _Pill(Icons.queue_music),
                label: "Listas",
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.settings, size: 25.0),
                activeIcon: _Pill(Icons.settings),
                label: "General",
              ),
            ],
          ),
        ),
      ),
    );
  }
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
