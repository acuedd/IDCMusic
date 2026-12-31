import 'package:church_of_christ/config/performance_setup.dart';
import 'package:church_of_christ/config/player_setup.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/ui/widgets/web_ribbon.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/app_scroll_behavior.dart';
import 'package:church_of_christ/config/rehearsal_providers.dart';
import 'package:church_of_christ/config/routes.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/ambient_color.dart';
import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/changelog_model.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/radio.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/home_notices_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/next_track_prefetcher.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/perf/frame_monitor.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/service/coffee_store.dart';
import 'package:church_of_christ/service/daily_notification_service.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/service/streak_publisher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show LicenseEntryWithLineBreaks, LicenseRegistry, kDebugMode;
import 'package:church_of_christ/ui/page/feature_tour_page.dart';
import 'package:church_of_christ/ui/widgets/next_cover_precacher.dart';
import 'package:church_of_christ/utils/text_scale.dart';
import 'package:flutter/services.dart';
import 'package:church_of_christ/player/audio/acaplayer_audio_handler.dart';
import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:church_of_christ/player/car/app_car_source.dart';
import 'package:church_of_christ/player/car/car_favorites.dart';
import 'package:church_of_christ/player/car/car_library.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:provider/provider.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:church_of_christ/service/playback_controls_service.dart';
import 'package:church_of_christ/service/system_ui.dart';
import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:church_of_christ/service/widget_cover_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Widget de inicio: solo existe en Android.
final WidgetBridge _widgetBridge = AppPlatform.isAndroid ? const MethodChannelWidgetBridge() : const NoopWidgetBridge();

/// Portadas en disco para el widget; en iOS no hay widget que las lea.
final WidgetCoverStore? _widgetCovers = AppPlatform.isAndroid ? WidgetCoverStore() : null;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // La licencia de Nunito (SIL OFL) aparece en Información › Agradecimientos › Licencias de software.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Nunito'], await rootBundle.loadString('assets/fonts/OFL-Nunito.txt'));
  });
  await StorageManager.init();
  final performance = await setUpPerformance();

  // Sesión multimedia: notificación, controles de pantalla de bloqueo y
  // Android Auto. No se espera antes de runApp para no retrasar el arranque;
  // SongModel espera a que termine antes de abrir la primera cola.
  final Future<void> audioReady =
      AcaplayerAudioHandler.init(
          notificationColor: AppPalette.accent, widgetBridge: _widgetBridge, coverStore: _widgetCovers);
  // Portada de respaldo para la notificación y la pantalla de bloqueo cuando
  // la canción no trae imagen: el logo de la app copiado a un archivo local.
  JustAudioEngine.fallbackArtUri = await _copyLogoForArtwork();
  // Sesión de audio "música": pausa al desconectar auriculares y cede/retoma
  // el foco en llamadas o avisos (just_audio gestiona las interrupciones con
  // esta configuración).
  try {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
  } catch (e) {
    debugPrint('audio_session no disponible: $e');
  }

  // Android 15+ obliga a dibujar de borde a borde (targetSdk 36). Se activa
  // también en versiones anteriores para que la app se vea igual en todas:
  // las pantallas ya respetan los insets con SafeArea.
  final systemUi = SystemUi();
  await systemUi.enableEdgeToEdge();
  runApp(MyApp(audioReady: audioReady, performance: performance, systemUi: systemUi));
}

class MyApp extends StatefulWidget {
  final Future<void> audioReady;
  final PerformanceModel performance;
  final SystemUi systemUi;

  const MyApp({super.key, required this.audioReady, required this.performance, required this.systemUi});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  /// Mide los tirones del primer minuto; solo si puede cambiar algo.
  late final _frames = FrameMonitor(onJank: widget.performance.onJank);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _frames.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => widget.systemUi.onLifecycle(state);

  /// Android avisa también cada vez que la app pasa a segundo plano, en
  /// cualquier teléfono: ahí Flutter ya suelta las imágenes y no hay que rebajar.
  @override
  void didHaveMemoryPressure() {
    final state = WidgetsBinding.instance.lifecycleState;
    final visible = state == null || state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    if (visible) widget.performance.onMemoryPressure();
  }

  void _watchFrames() {
    final performance = widget.performance;
    // En debug todo va a tirones y la rebaja se queda guardada.
    if (kDebugMode || performance.mode != PerformanceMode.auto || performance.detected == PerformanceTier.low) return;
    _frames.start();
  }

  /// Letras con copia en disco: la usan el reproductor y las descargas.
  final _lyrics = LyricsRepository();

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  /// "Seguir escuchando": recupera la última cola en pausa. Primero se cargan
  /// las descargas para que las pistas guardadas suenen desde el archivo local.
  bool _restoreStarted = false;

  /// La app ya no tiene cuenta: borra las claves que dejó el login con Google
  /// en instalaciones anteriores.
  Future<void> _clearLegacySession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k in const ['userloged', 'googleUID', 'tokenGenius', 'token_user']) {
        await prefs.remove(k);
      }
    } catch (e) {
      debugPrint('no se pudo limpiar la sesión anterior: $e');
    }
  }

  /// Android 13+ exige el permiso POST_NOTIFICATIONS. Android puro muestra los
  /// controles de reproducción aunque se deniegue, pero One UI (Samsung) los
  /// oculta si la app tiene las notificaciones bloqueadas. Se pide mientras el
  /// sistema lo permita (Android deja de mostrar el diálogo tras dos negativas);
  /// cuando ya no se puede pedir, Ajustes y el aviso al reproducir llevan al
  /// ajuste del sistema.
  Future<void> _requestNotificationPermission() async {
    if (!AppPlatform.isAndroid) return;
    try {
      final status = await Permission.notification.status;
      if (status.isGranted || status.isPermanentlyDenied) return;
      await Permission.notification.request();
    } catch (e) {
      debugPrint('no se pudo pedir el permiso de notificaciones: $e');
    }
  }

  final _controls = PlaybackControlsService();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  bool _hiddenControlsWarned = false;

  /// Al empezar a sonar la primera canción con los controles ocultos (One UI
  /// los esconde si la app o la categoría están bloqueadas), avisa una vez por
  /// sesión con acceso directo al ajuste que los activa.
  Future<void> _warnIfControlsHidden() async {
    if (_hiddenControlsWarned || !_controls.isSupported) return;
    final status = await _controls.status();
    if (!status.controlsHidden) return;
    _hiddenControlsWarned = true;
    _messengerKey.currentState?.showSnackBar(SnackBar(
      duration: const Duration(seconds: 8),
      content: const Text('Los controles de reproducción están ocultos: activa las notificaciones de Acaplayer'),
      action: SnackBarAction(
        label: 'Activar',
        onPressed: () => status.channelBlocked
            ? _controls.openChannelSettings()
            : _controls.openNotificationSettings(),
      ),
    ));
  }

  void _restoreSession(BuildContext context) {
    if (_restoreStarted) return;
    _restoreStarted = true;
    final songModel = context.read<SongModel>();
    final downloads = context.read<DownloadModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _watchFrames();
      await _clearLegacySession();
      await _requestNotificationPermission();
      songModel.songStarted.listen((_) => _warnIfControlsHidden());
      try {
        if (!AppPlatform.isWeb || AppFeatures.downloads) await downloads.load();
      } catch (e) {
        debugPrint('descargas no disponibles al restaurar: $e');
      }
      await songModel.restoreLastSession(localPathOf: downloads.localPathFor);
    });
    _wireCar(context, songModel, downloads);
  }

  /// Da al coche la biblioteca de la app y la forma de arrancar una lista:
  /// la cola se arma en `SongModel` igual que al tocar una lista en pantalla.
  void _wireCar(BuildContext context, SongModel songModel, DownloadModel downloads) {
    final favorites = context.read<FavoriteModel>();
    final source = AppCarSource(
      favorites: favorites,
      playlists: context.read<PlaylistsModel>(),
      history: context.read<HistoryModel>(),
      downloads: downloads,
      local: context.read<LocalSongsModel>(),
      home: context.read<HomeModel>(),
    );
    widget.audioReady.then((_) {
      final handler = AcaplayerAudioHandler.instance;
      if (handler == null) return;
      handler.library = CarLibrary(source);
      handler.onPlaySongs = (songs, index) {
        songModel.setQueue(songs, localPathOf: downloads.localPathFor);
        songModel.open(startIndex: index);
      };
      connectCarFavorites(handler, favorites, queue: () => songModel.songs);
      handler.onPlay = () async {
        if (!songModel.hasRestoredSession) return false;
        await songModel.open();
        return true;
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel(performance: widget.performance)),
        ChangeNotifierProvider<PerformanceModel>.value(value: widget.performance),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        Provider<LyricsRepository>.value(value: _lyrics),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel(lyrics: _lyrics)),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) {
          final local = LocalSongsModel();
          if (!AppPlatform.isWeb) local.load();
          return local;
        }),
        ChangeNotifierProvider<PlaylistsModel>(create: (_) => PlaylistsModel()..load()),
        ChangeNotifierProvider<HomeModel>(create: (_) => HomeModel()),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()..load()),
        // Racha de escucha para el widget de inicio; como solo observa, sin
        // `lazy: false` no se crearía.
        Provider<StreakPublisher>(
          lazy: false,
          create: (context) {
            final history = context.read<HistoryModel>();
            final publisher = StreakPublisher(history: history, bridge: _widgetBridge);
            history.load().then((_) => publisher.start());
            return publisher;
          },
          dispose: (_, publisher) => publisher.dispose(),
        ),
        ChangeNotifierProvider<SongNotesModel>(create: (_) => SongNotesModel()..load()),
        // Cada canción que empieza a sonar queda en el historial local. La
        // suscripción vive lo mismo que el SongModel (se cierra en su dispose).
        ChangeNotifierProvider<SongModel>(create: (context) {
          final history = context.read<HistoryModel>();
          final home = context.read<HomeModel>();
          final profile = widget.performance.profile;
          final model = SongModel(
              ready: widget.audioReady,
              positionPeriod: profile.positionPeriod,
              audioBufferSeconds: profile.audioBufferSeconds,
              shuffleMax: profile.shuffleMax,
              crossfadeAllowed: profile.crossfadeAllowed);
          // Una descarga borrada fuera de la app sale de la lista y del total.
          final downloads = context.read<DownloadModel>();
          model.onLocalSourceFailed = () => downloads.refreshSizes();
          model.songStarted.listen(history.record);
          model.songListened.listen((e) => history.addListened(e.$1, e.$2));
          model.listenCheckpoint.listen((e) => history.addListened(e.$1, e.$2, checkpoint: true));
          // Radio local: al terminar la cola sigue con canciones parecidas.
          model.radioSource = (last, exclude) => radioFor(last, home.catalog,
              history: history.recent.take(30).map((s) => '${s.songid}'), exclude: exclude);
          return model;
        }),
        // Nadie lo lee desde la interfaz: sin `lazy: false` no se crearía.
        Provider<NextTrackPrefetcher>(
          lazy: false,
          create: (context) => setUpNextTrackPrefetcher(
              songs: context.read<SongModel>(),
              lyrics: _lyrics,
              downloads: context.read<DownloadModel>(),
              policy: widget.performance.profile.nextLyricsPolicy),
          dispose: (_, prefetcher) => prefetcher.dispose(),
        ),
        // Color de la portada para el fondo del estilo Vidrio. Observa desde el
        // arranque: al abrir una pantalla el color ya está calculado.
        ChangeNotifierProvider<AmbientColor>(
          lazy: false,
          create: (context) => AmbientColor(
              songs: context.read<SongModel>(),
              performance: widget.performance,
              theme: context.read<ThemeModel>()),
        ),
        // Mensaje del día (Inicio y notificación diaria local). La canción
        // sugerida sale del catálogo ya cargado.
        ChangeNotifierProvider<DailyMessageModel>(create: (context) {
          final home = context.read<HomeModel>();
          final model = DailyMessageModel(
              notifier: AppFeatures.dailyNotification ? LocalDailyNotifier() : null,
              songs: () => home.catalog.songs,
              widgetBridge: _widgetBridge,
              coverStore: _widgetCovers);
          model.load().then((_) => model.initNotifications());
          return model;
        }),
        // Mascota del widget de inicio y anclaje desde Ajustes.
        ChangeNotifierProvider<WidgetSettingsModel>(
            create: (_) => WidgetSettingsModel(bridge: _widgetBridge)..load()),
        ChangeNotifierProvider<ChangelogModel>(create: (_) => ChangelogModel()),
        // «Invítame un café»: escucha las compras desde el arranque para no
        // perder una que Google Play confirme tarde.
        ChangeNotifierProvider<SupportModel>(
            create: (_) => SupportModel(store: AppPlatform.isWeb ? const NoopCoffeeStore() : null)..load()),
        // Avisos discretos de Inicio: calificar la app y el himnario EnUnisono.
        ChangeNotifierProvider<HomeNoticesModel>(
            create: (_) => HomeNoticesModel(tourPending: FeatureTourPage.isPending)..load()),
        // Enlaces compartidos (https://acaplayer.info/s/<id>): se escuchan desde
        // el arranque y la pestaña principal los atiende cuando está lista.
        Provider<DeepLinkHandler>(
          create: (_) => DeepLinkHandler()..start(),
          dispose: (_, h) => h.dispose(),
        ),
        // Estado de los controles de reproducción y acceso a los ajustes del
        // sistema que los activan (Ajustes › Reproducción).
        Provider<PlaybackControlsService>.value(value: _controls),
        // Modo clásico / ensayo (Ajustes › Modo ensayo) y lo del modo ensayo.
        ChangeNotifierProvider<AppModeModel>(create: (_) => AppModeModel()),
        ...rehearsalProviders(),
        // Repertorios del modo ensayo (Listas y enlaces compartidos).
        ChangeNotifierProvider<RepertoiresModel>(create: (_) => RepertoiresModel()..load()),
      ],
      child: Consumer<ThemeModel>(
        builder: (context, themeModel, child) {
          _restoreSession(context);
          return RefreshConfiguration(
            hideFooterWhenNotFull: true,
            child: MaterialApp(
              title: 'Acaplayer',
              scrollBehavior: AppScrollBehavior(web: AppPlatform.isWeb),
              navigatorKey: navigatorKey,
              scaffoldMessengerKey: _messengerKey,
              debugShowCheckedModeBanner: false,
              theme: themeModel.themeData(),
              darkTheme: themeModel.themeData(platformDarkMode: true),
              onGenerateRoute: RouteIDC.generateRoute,
              initialRoute: RouteName.splash,
              // La fuente del sistema se respeta hasta 1.5×: más allá, las
              // fichas, botones y cabeceras dejan de caber en un teléfono.
              // La cinta «WEB x.y.z» va por fuera de todo: sale en cualquier captura.
              builder: (context, child) => WebRibbon(child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: kMaxTextScale,
                // «Animaciones» apagado en Ajustes vale lo mismo que «Quitar
                // animaciones» del sistema: todo widget que lo consulta se queda
                // quieto. En gama baja se apagan solas.
                child: withoutAnimationsIf(
                  !themeModel.animations || !context.select<PerformanceModel, bool>((m) => m.profile.animations),
                  child: AnnotatedRegion<SystemUiOverlayStyle>(
                    value: systemUiOverlayStyleFor(Theme.of(context).brightness),
                    child: AdaptiveOrientation(child: NextCoverPrecacher(child: child ?? const SizedBox.shrink())),
                  ),
                ),
              )),
            ),
          );
        },
      ),
    );
  }
}

/// Marca `disableAnimations` en el MediaQuery cuando [off] es verdadero; si no,
/// deja lo que diga el sistema. El árbol es el mismo en ambos casos: el nivel
/// puede cambiar con cualquier pantalla abierta y no debe reconstruirla entera.
Widget withoutAnimationsIf(bool off, {required Widget child}) => Builder(
      builder: (context) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(disableAnimations: off || media.disableAnimations),
          child: child,
        );
      },
    );

Future<Uri?> _copyLogoForArtwork() async {
  if (AppPlatform.isWeb) return null;
  try {
    final file = File('${StorageManager.documentsDirectory.path}/artwork_fallback.png');
    if (!file.existsSync()) {
      final data = await rootBundle.load('assets/icons/acamusic.png');
      await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
    }
    return file.uri;
  } catch (e) {
    debugPrint('portada de respaldo no disponible: $e');
    return null;
  }
}

/// Barras de estado y navegación transparentes sobre el contenido (edge-to-edge),
/// con iconos claros en tema oscuro y oscuros en tema claro. En Android manda
/// `statusBarIconBrightness`; `statusBarBrightness` solo aplica en iOS.
SystemUiOverlayStyle systemUiOverlayStyleFor(Brightness brightness) {
  final icons = brightness == Brightness.dark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    statusBarBrightness: brightness,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: icons,
    systemNavigationBarContrastEnforced: false,
  );
}
