import 'dart:io';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/catalog_cache.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/home_model.dart';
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
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/result_section.dart';
import 'package:church_of_christ/ui/widgets/quick_access.dart';
import 'package:church_of_christ/ui/widgets/recently_songs.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/ui/widgets/streak_pill.dart';
import 'package:church_of_christ/ui/widgets/support_reminder.dart';
import 'package:church_of_christ/ui/widgets/platforms_notice.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/app_version.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/app_platform.dart';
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
    // La web siempre es la última: no hay tienda que consultar.
    if (AppPlatform.isWeb) return;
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

    if (AppFeatures.inAppUpdate) {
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
    final home = context.watch<HomeModel>();

    return AmbientPage(
      // El ancho lo decide el shell.
      maxWidth: double.infinity,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).requestFocus(FocusNode()),
        child: SafeArea(
          bottom: false,
          child: Column(children: <Widget>[
            _header(context),
            // Con el contexto de dentro de la página, que conoce lo que tapan
            // la barra y el mini reproductor.
            Expanded(child: Builder(builder: (context) => _body(context, home))),
          ]),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final muted = mutedOnAmbientOf(context);
    // La barra lateral ya muestra el nombre de la app, «Buscar» y la racha.
    final besideSidebar = windowClassFor(context) == WindowClass.expanded;
    // En el riel la racha también va al pie.
    final besideNav = windowClassFor(context) != WindowClass.compact;
    const titleStyle = TextStyle(fontSize: 24, fontWeight: FontWeight.w900);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 10, 4),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: besideSidebar
                    ? Text(_greeting, style: titleStyle)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_greeting, style: TextStyle(fontSize: 12, color: muted)),
                          const Text('Acaplayer', style: titleStyle),
                        ],
                      ),
              ),
              if (!besideNav) const StreakPill(compact: true),
              IconButton(
                tooltip: 'Acerca de la app',
                icon: const Icon(Icons.help_outline),
                color: muted,
                iconSize: 26,
                onPressed: () => Navigator.push(context, SlideTopRouteBuilder(const WelcomeScreen(popRoute: true))),
              ),
            ],
          ),
          if (!besideSidebar) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: GlassSurface(
                layer: GlassLayer.raised,
                blur: false,
                borderRadius: BorderRadius.circular(24),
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
            ),
          ],
        ],
      ),
    );
  }

  Widget _body(BuildContext context, HomeModel home) {
    if (home.busy && !home.hasData) return const HomeSkeleton();
    if (home.error && !home.hasData) {
      // Sin catálogo no hay Inicio, pero la biblioteca local sí funciona.
      return SafeArea(
        top: false,
        child: ViewStateErrorWidget(
          error: home.viewStateError!,
          onPressed: home.initData,
          secondary: TextButton.icon(
            onPressed: () => LibraryPage.open(context),
            icon: const Icon(Icons.library_music_outlined, size: 18),
            label: const Text('Ir a mi biblioteca'),
          ),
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
    // Con ancho de sobra, el mensaje del día y los accesos comparten fila.
    final sideBySide = windowClassFor(context) == WindowClass.expanded && DailyMessageCard.isVisible(context);

    return SmartRefresher(
      header: const WaterDropHeader(),
      controller: home.refreshController,
      onRefresh: () async {
        await home.refresh();
        if (context.mounted) home.showErrorMessage(context);
      },
      child: ListView(
        padding: EdgeInsets.only(bottom: AmbientPage.bottomPadding(context)),
        children: <Widget>[
          // En ventanas con riel o barra lateral el aviso vive allí.
          if (windowClassFor(context) == WindowClass.compact) const PlatformsNotice(style: PlatformsNoticeStyle.banner),
          if (home.offline) _OfflineBanner(home: home),
          if (sideBySide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(flex: 3, child: DailyMessageCard()),
                Expanded(
                  flex: 2,
                  child: QuickAccess(
                    catalog: catalog,
                    maxPerRow: 2,
                    // La separación con el mensaje ya la da su margen derecho.
                    padding: const EdgeInsets.only(top: DailyMessageCard.topMargin, right: 20),
                  ),
                ),
              ],
            )
          else
            const DailyMessageCard(),
          if (AppFeatures.support && SupportReminder.due(context)) const SupportReminder(),
          if (!sideBySide) ...[
            const SizedBox(height: 8),
            QuickAccess(catalog: catalog),
          ],
          const MostPlayedSection(),
          if (themes.isNotEmpty) ...[
            HomeSectionTitle(title: 'Temas'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: GlassSurface(
                blur: false,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
            ),
          ],
          if (novedades.isNotEmpty) ...[
            HomeSectionTitle(
                title: 'Novedades', action: 'Ver todo', onAction: () => LibraryPage.open(context, initialTab: 0)),
            SizedBox(
              height: 212,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: novedades.length,
                itemBuilder: (context, i) => _AlbumCard(collection: novedades[i], catalog: catalog),
              ),
            ),
          ],
          if (artists.isNotEmpty) ...[
            HomeSectionTitle(
                title: 'Artistas', action: 'Ver todo', onAction: () => LibraryPage.open(context, initialTab: 1)),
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
            ResultPanel(children: [
              for (var i = 0; i < discover.length; i++) SongItem(song: discover[i], songs: discover, index: i),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: GlassSurface(
        blur: false,
        borderRadius: BorderRadius.circular(12),
        padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
        child: Row(
          children: [
            Icon(Icons.cloud_off, size: 18, color: muted),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text,
                  style: TextStyle(fontSize: 12, color: muted), maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
            TextButton(onPressed: home.refresh, child: const Text('Reintentar')),
          ],
        ),
      ),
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      // La fila deja alto de sobra para la letra grande: la tarjeta no lo llena.
      child: Align(
          alignment: Alignment.topCenter,
          child: GlassSurface(
            blur: false,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              onTap: () => Navigator.push(context, SlideLeftRouteBuilder(AlbumsPage(collection))),
              child: Container(
                width: 148,
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CoverArt(
                        imageUrl: collection.path_image,
                        label: collection.name_collection ?? '',
                        seed: collection.id,
                        size: 132,
                        radius: 14),
                    const SizedBox(height: 6),
                    Text(collection.name_collection ?? '',
                        style: GetTextStyle.M(context), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('${collection.fullname ?? ''} · $n',
                        style: GetTextStyle.S(context).copyWith(color: AppPalette.mutedOf(context)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ),
          )),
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
            Text(artist.name,
                style: GetTextStyle.SM(context),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center),
            Text('$n ${n == 1 ? "canción" : "canciones"}',
                style: GetTextStyle.S(context).copyWith(color: mutedOnAmbientOf(context)),
                maxLines: 1,
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
