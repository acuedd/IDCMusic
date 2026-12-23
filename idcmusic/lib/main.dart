import 'package:church_of_christ/config/routes.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/changelog_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/service/authenticate.dart';
import 'package:church_of_christ/service/push_notificacions_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await StorageManager.init();

  // Notificación y controles de pantalla de bloqueo. No se espera antes de
  // runApp para no retrasar el arranque; SongModel espera a que termine antes
  // de abrir la primera cola.
  final audioReady = JustAudioBackground.init(
    androidNotificationChannelId: 'gt.com.acuedd.idcmusic.channel.audio',
    androidNotificationChannelName: 'Reproducción',
    androidNotificationOngoing: true,
  );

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

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<PlaylistsModel>(create: (_) => PlaylistsModel()..load()),
        ChangeNotifierProvider<HomeModel>(create: (_) => HomeModel()),
        ChangeNotifierProvider<SongModel>(create: (_) => SongModel(ready: widget.audioReady)),
        ChangeNotifierProvider<ChangelogModel>(create: (_) => ChangelogModel()),
        ChangeNotifierProvider<Authentication>(create: (_) => Authentication.instance()),
      ],
      child: Consumer<ThemeModel>(
        builder: (context, themeModel, child) {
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
