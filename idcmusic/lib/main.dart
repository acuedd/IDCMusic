import 'package:church_of_christ/config/routes.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/changelog_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/service/push_notificacions_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:church_of_christ/player/audio/just_audio_engine.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'dart:io';

import 'package:audio_session/audio_session.dart';
import 'package:provider/provider.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await StorageManager.init();

  // Notificación y controles de pantalla de bloqueo. No se espera antes de
  // runApp para no retrasar el arranque; SongModel espera a que termine antes
  // de abrir la primera cola.
  final audioReady = JustAudioBackground.init(
    androidNotificationChannelId: 'gt.com.acuedd.idcmusic.channel.audio',
    androidNotificationChannelName: 'Reproducción',
    androidNotificationChannelDescription: 'Controles de la música en reproducción',
    androidNotificationOngoing: true,
    androidNotificationIcon: 'drawable/ic_stat_acaplayer',
    notificationColor: AppPalette.accent,
  );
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

  await SystemChrome.setPreferredOrientations(
      [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  runApp(MyApp(audioReady: audioReady));

  // Firebase (push) se inicializa después del primer frame; si no está
  // configurado en esta build, simplemente no hay push.
  PushNotificationProvider.initialize();
}

class MyApp extends StatefulWidget {
  final Future<void> audioReady;

  const MyApp({super.key, required this.audioReady});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    PushNotificationProvider.mensajes.listen((argumento) {
      navigatorKey.currentState?.pushNamed('/notifications', arguments: argumento);
    });
  }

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

  void _restoreSession(BuildContext context) {
    if (_restoreStarted) return;
    _restoreStarted = true;
    final songModel = context.read<SongModel>();
    final downloads = context.read<DownloadModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _clearLegacySession();
      try {
        await downloads.load();
      } catch (e) {
        debugPrint('descargas no disponibles al restaurar: $e');
      }
      await songModel.restoreLastSession(localPathOf: downloads.localPathFor);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel()..load()),
        ChangeNotifierProvider<PlaylistsModel>(create: (_) => PlaylistsModel()..load()),
        ChangeNotifierProvider<HomeModel>(create: (_) => HomeModel()),
        ChangeNotifierProvider<SongModel>(create: (_) => SongModel(ready: widget.audioReady)),
        ChangeNotifierProvider<ChangelogModel>(create: (_) => ChangelogModel()),
      ],
      child: Consumer<ThemeModel>(
        builder: (context, themeModel, child) {
          _restoreSession(context);
          return RefreshConfiguration(
            hideFooterWhenNotFull: true,
            child: MaterialApp(
              navigatorKey: navigatorKey,
              debugShowCheckedModeBanner: false,
              theme: themeModel.themeData(),
              darkTheme: themeModel.themeData(platformDarkMode: true),
              onGenerateRoute: RouteIDC.generateRoute,
              initialRoute: RouteName.splash,
            ),
          );
        },
      ),
    );
  }
}

Future<Uri?> _copyLogoForArtwork() async {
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
