import 'package:church_of_christ/utils/downloads_flag.dart';
import 'dart:io';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/catalog_cache.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/provider/view_state_widget.dart';
import 'package:church_of_christ/service/base_repository.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/page/feature_tour_page.dart';
import 'package:church_of_christ/ui/page/library/library_page.dart';
import 'package:church_of_christ/ui/page/search_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/page/welcome_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/daily_message_card.dart';
import 'package:church_of_christ/ui/widgets/skeleton.dart';
import 'package:church_of_christ/ui/widgets/dialog_presentation.dart';
import 'package:church_of_christ/ui/widgets/home_sections.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/recently_songs.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/ui/widgets/support_reminder.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/app_version.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:church_of_christ/utils/text_scale.dart';
import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';

/// Inicio: todo se deriva del catálogo cargado por [HomeModel], sin pedir
/// nada extra al backend. Secciones: accesos rápidos, tus más escuchadas (historial local), temas,
/// novedades, artistas, descubre hoy y lo más reciente.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with AutomaticKeepAliveClientMixin {
  final _inputController = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<HomeModel>().ensureLoaded();
      // Cuenta el día de uso para el recordatorio de apoyo (ver SupportModel).
      if (mounted) context.read<SupportModel?>()?.recordUsage();
    });
    // Guía de novedades, una vez por versión. Con retraso para no pisar el
    // aviso inicial ni el permiso de notificaciones del arranque.
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) FeatureTourPage.showIfPending(context);
    });
    Future.delayed(Duration.zero, _checkVersion);
  }

  /// Aviso de actualización. En Android la fuente es Play (in-app updates):
  /// solo avisa si Play tiene una versión más nueva instalable. Si la app no
  /// viene de Play (APK suelto, emulador), se consulta el backend y se avisa
  /// solo cuando informa una versión mayor que la instalada. Una respuesta
  /// "versión desconocida" del backend ya no se interpreta como "actualiza".
  Future<void> _checkVersion() async {
    final packageInfo = await PackageInfo.fromPlatform();
    final version = packageInfo.version;
    final packageName = packageInfo.packageName;
    final appName = packageInfo.appName;
    final os = Platform.operatingSystem;

    void askUpdate(Future<void> Function() update) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => PresentationDialog.goStore(context, update, "Actualizar", appName, false),
      );
    }

    Future<void> openStore() => InAppReview.instance.openStoreListing(appStoreId: Url.appStoreID);

    if (Platform.isAndroid) {
      try {
        final info = await InAppUpdate.checkForUpdate();
        if (!mounted) return;
        if (info.updateAvailability == UpdateAvailability.updateAvailable) {
          askUpdate(() async {
            try {
              if (info.immediateUpdateAllowed) {
                await InAppUpdate.performImmediateUpdate();
              } else {
                await openStore();
              }
            } catch (e) {
              debugPrint('in-app update: $e');
              await openStore();
            }
          });
        }
        return; // Play respondió: es la fuente de verdad.
      } catch (e) {
        debugPrint('in-app update no disponible (¿instalación fuera de Play?): $e');
      }
    }

    try {
      final value = await BaseRepository.getLastVersionApp(os, packageName, version: version);
      if (!mounted) return;
      if (value["valido"] == 1 && AppVersion.isNewer('${value["version"]}', version)) {
        askUpdate(openStore);
      }
    } catch (e) {
      // Sin red no hay comprobación de versión; no es un error para el usuario.
      debugPrint('versionApp no disponible: $e');
    }
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Buenos días';
    if (h < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // Solo interesa si hay cola: el mini reproductor ya escucha el resto.
    final hasSongs = context.select<SongModel, bool>((m) => m.hasSongs);
    final home = context.watch<HomeModel>();

    return Scaffold(
      body: GestureDetector(
        onTap: () => FocusScope.of(context).requestFocus(FocusNode()),
        child: SafeArea(
          child: Column(children: <Widget>[
            _header(context),
            Expanded(child: _body(context, home)),
          ]),
        ),
      ),
      bottomNavigationBar: hasSongs && !ShellScope.hostsPlayer(context) ? BottomAppBar(child: PlayerWidget(context.read<SongModel>())) : null,
    );
  }

  Widget _header(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 10, 4),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_greeting, style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
                    Text('Acaplayer', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Acerca de la app',
                icon: const Icon(Icons.help_outline),
                color: AppPalette.mutedOf(context),
                iconSize: 26,
                onPressed: () => Navigator.push(context, SlideTopRouteBuilder(const WelcomeScreen(popRoute: true))),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            margin: const EdgeInsets.only(right: 10),
            decoration: BoxDecoration(color: accent.withAlpha(AppPalette.isDark(context) ? 56 : 50), borderRadius: BorderRadius.circular(23.0)),
            child: TextField(
              style: const TextStyle(fontSize: 15.0),
              controller: _inputController,
              readOnly: true,
              textInputAction: TextInputAction.search,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchPage())),
              decoration: InputDecoration(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                prefixIcon: Icon(Icons.search),
                hintText: 'Buscar canción, artista, álbum o tema',
                hintStyle: TextStyle(color: AppPalette.mutedOf(context), fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, HomeModel home) {
    if (home.busy && !home.hasData) return const HomeSkeleton();
    if (home.error && !home.hasData) {
      // Sin catálogo no hay Inicio, pero la biblioteca local sí funciona.
      return ViewStateErrorWidget(
        error: home.viewStateError!,
        onPressed: home.initData,
        secondary: TextButton.icon(
          onPressed: () => LibraryPage.open(context),
          icon: const Icon(Icons.library_music_outlined, size: 18),
          label: const Text('Ir a mi biblioteca'),
        ),
      );
    }
    final catalog = home.catalog;
    // Con el catálogo listo, la notificación diaria ya puede nombrar la canción.
    if (catalog.songs.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<DailyMessageModel?>()?.scheduleOnceWithCatalog();
      });
    }
    final discover = catalog.discover(n: 8);
    final novedades = catalog.novedades;
    final artists = catalog.topArtists(8);
    final themes = catalog.themes(8);

    return SmartRefresher(
      header: const WaterDropHeader(),
      controller: home.refreshController,
      onRefresh: () async {
        await home.refresh();
        if (context.mounted) home.showErrorMessage(context);
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: <Widget>[
          if (home.offline) _OfflineBanner(home: home),
          const DailyMessageCard(),
          if (!Platform.isIOS && SupportReminder.due(context)) const SupportReminder(),
          const SizedBox(height: 8),
          _QuickAccess(catalog: catalog),
          const MostPlayedSection(),
          if (themes.isNotEmpty) ...[
            HomeSectionTitle(title: 'Temas'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final t in themes)
                    ActionChip(
                      label: Text(t),
                      onPressed: () => SongListPage.open(context, title: t, songs: catalog.songsWithTag(t)),
                    ),
                ],
              ),
            ),
          ],
          if (novedades.isNotEmpty) ...[
            HomeSectionTitle(title: 'Novedades', action: 'Ver todo', onAction: () => LibraryPage.open(context, initialTab: 0)),
            SizedBox(
              height: 196,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: novedades.length,
                itemBuilder: (context, i) => _AlbumCard(collection: novedades[i], catalog: catalog),
              ),
            ),
          ],
          if (artists.isNotEmpty) ...[
            HomeSectionTitle(title: 'Artistas', action: 'Ver todo', onAction: () => LibraryPage.open(context, initialTab: 1)),
            SizedBox(
              height: 140,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: artists.length,
                itemBuilder: (context, i) => _ArtistBubble(artist: artists[i]),
              ),
            ),
          ],
          if (discover.isNotEmpty) ...[
            HomeSectionTitle(title: 'Descubre hoy', subtitle: 'cambia cada día'),
            for (var i = 0; i < discover.length; i++) SongItem(song: discover[i], songs: discover, index: i),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                onPressed: () => LibraryPage.open(context, initialTab: 2),
                child: Text('Ver las ${catalog.songs.length} canciones'),
              ),
            ),
          ],
          if (home.songsRecently.isNotEmpty) RecentlySongs(home.songsRecently),
        ],
      ),
    );
  }
}

/// Aviso discreto cuando la red falló y se muestra el catálogo guardado.
class _OfflineBanner extends StatelessWidget {
  final HomeModel home;
  const _OfflineBanner({required this.home});

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    final at = home.cachedAt;
    final text = 'Sin conexión · catálogo guardado${at == null ? '' : ' · actualizado ${relativeAge(at)}'}';
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
      decoration: BoxDecoration(color: AppPalette.surface2Of(context), borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(Icons.cloud_off, size: 18, color: muted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 12, color: muted), maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          TextButton(onPressed: home.refresh, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}

class _QuickAccess extends StatelessWidget {
  final Catalog catalog;
  const _QuickAccess({required this.catalog});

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
            : () => SongListPage.open(context, title: 'Nuevas', subtitle: 'Lo último que se publicó', songs: List<Song>.from(recent)),
      ),
      if (!history.isEmpty) const HistoryQuickCard(),
    ];
    // Con la fuente del sistema agrandada, cuatro fichas en una fila dejan
    // los títulos en «Ale…»: van de dos en dos.
    final perRow = isLargeText(context) ? 2 : cards.length;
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
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          rows[i],
        ],
      ]),
    );
  }
}

class _AlbumCard extends StatelessWidget {
  final Collection collection;
  final Catalog catalog;
  const _AlbumCard({required this.collection, required this.catalog});

  @override
  Widget build(BuildContext context) {
    final n = catalog.songsOfCollection(collection).length;
    return InkWell(
      onTap: () => Navigator.push(context, SlideLeftRouteBuilder(AlbumsPage(collection))),
      child: Container(
        width: 132,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CoverArt(imageUrl: collection.path_image, label: collection.name_collection ?? '', seed: collection.id, size: 132, radius: 16),
            const SizedBox(height: 6),
            Text(collection.name_collection ?? '', style: GetTextStyle.M(context), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text('${collection.fullname ?? ''} · $n', style: GetTextStyle.S(context), maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
  }
}

class _ArtistBubble extends StatelessWidget {
  final ArtistStats artist;
  const _ArtistBubble({required this.artist});

  @override
  Widget build(BuildContext context) {
    final n = artist.songs.length;
    return InkWell(
      onTap: () => ArtistDetailPage.open(context, artist.name),
      child: Container(
        width: 92,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          children: [
            CoverArt(imageUrl: artist.image, label: artist.name, seed: artist.id, size: 84, circle: true),
            const SizedBox(height: 6),
            Text(artist.name, style: GetTextStyle.SM(context), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
            Text('$n ${n == 1 ? "canción" : "canciones"}', style: GetTextStyle.S(context), maxLines: 1, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
