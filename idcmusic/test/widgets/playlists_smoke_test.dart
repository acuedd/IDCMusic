import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/ui/page/playlists/playlist_page.dart';
import 'package:church_of_christ/ui/page/tab/playlists_page.dart';
import 'package:flutter/material.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

void main() {
  late PlaylistsModel playlists;
  late SongModel songModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    playlists = PlaylistsModel();
    songModel = SongModel(engine: FakeEngine());
  });

  tearDown(() => songModel.dispose());

  Widget wrap(Widget child) => MultiProvider(
        providers: [
          ChangeNotifierProvider<PlaylistsModel>.value(value: playlists),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
          ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
          ChangeNotifierProvider<HomeModel>(create: (_) => HomeModel()),
          ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
          ChangeNotifierProvider<SongNotesModel>(create: (_) => SongNotesModel()),
        ],
        child: MaterialApp(
          // Sin animaciones: el icono de la lista vacía late en bucle y
          // pumpAndSettle no terminaría.
          builder: (context, child) =>
              MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
          home: child,
        ),
      );

  testWidgets('pestaña Listas vacía muestra la ayuda y el botón Nueva lista', (tester) async {
    await tester.pumpWidget(wrap(const PlaylistsPage()));
    expect(find.text('Mis listas'), findsOneWidget);
    expect(find.text('Nueva lista'), findsOneWidget);
    expect(find.text('Aún no tienes listas'), findsOneWidget);
    expect(find.text('Crea una o toca «Agregar a lista» en cualquier canción'), findsOneWidget);
  });

  testWidgets('Nueva lista: el diálogo valida el nombre y crea la lista', (tester) async {
    await tester.pumpWidget(wrap(const PlaylistsPage()));
    await tester.tap(find.text('Nueva lista'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pump();
    expect(find.text('Escribe un nombre'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  Culto  ');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(playlists.playlists.single.name, 'Culto');
    // Se abre el detalle de la lista recién creada.
    expect(find.byType(PlaylistPage), findsOneWidget);
    expect(find.textContaining('Esta lista está vacía'), findsOneWidget);
  });

  testWidgets('«Crear una lista» del estado vacío abre el mismo diálogo', (tester) async {
    await tester.pumpWidget(wrap(const PlaylistsPage()));
    await tester.tap(find.text('Crear una lista'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Culto');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(playlists.playlists.single.name, 'Culto');
    expect(find.byType(PlaylistPage), findsOneWidget);
  });

  testWidgets('detalle con canciones: Reproducir arma la cola en el SongModel', (tester) async {
    final p = (await playlists.create('Domingo', songs: [
      Song(songid: 1, title: 'Uno', author: 'Coro', url: 'http://x/1.mp3'),
      Song(songid: 2, title: 'Dos', author: 'Coro', url: 'http://x/2.mp3'),
    ]))!;
    await tester.pumpWidget(wrap(PlaylistPage(playlistId: p.id)));
    expect(find.text('Uno'), findsOneWidget);
    expect(find.text('Dos'), findsOneWidget);
    expect(find.byTooltip('Aleatorio'), findsOneWidget);
    await tester.tap(find.text('Reproducir'));
    await tester.pump();
    expect(songModel.songs.map((s) => s.songid), [1, 2]);
    expect(songModel.currentSongIndex, 0);
    // Se abrió el reproductor; la apertura real ocurre tras el primer frame.
    await tester.pump();
    expect((songModel.engine as FakeEngine).calls, ['setQueue:2:0', 'play']);
    // Cancela el temporizador de carga antes de que el framework verifique timers.
    await songModel.stop();
    await tester.pumpWidget(const SizedBox());
    // El marquee del reproductor deja un último Future.delayed al desmontarse.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('lista eliminada mientras está abierta muestra aviso', (tester) async {
    await tester.pumpWidget(wrap(const PlaylistPage(playlistId: 'nope')));
    expect(find.text('Esta lista ya no existe'), findsOneWidget);
  });

  testWidgets('TC-006 la sección Repertorios aparece solo en modo ensayo', (tester) async {
    final reps = RepertoiresModel();
    await reps.create('Navidad');
    final mode = AppModeModel(prefs: StorageManager.sharedPreferences);
    await mode.setMode(AppMode.rehearsal);
    Widget page() => MultiProvider(providers: [
          ChangeNotifierProvider<AppModeModel>.value(value: mode),
          ChangeNotifierProvider<RepertoiresModel>.value(value: reps),
        ], child: wrap(const PlaylistsPage()));
    await tester.pumpWidget(page());
    expect(find.text('REPERTORIOS'), findsOneWidget);
    expect(find.text('Navidad'), findsOneWidget);
    expect(find.text('0 cantos'), findsOneWidget);
    expect(find.text('Nuevo repertorio'), findsOneWidget);

    await mode.setMode(AppMode.classic);
    await tester.pump();
    expect(find.text('REPERTORIOS'), findsNothing);
    expect(find.text('Navidad'), findsNothing);
    expect(find.text('Aún no tienes listas'), findsOneWidget);
    expect(find.text('Crea una o toca «Agregar a lista» en cualquier canción'), findsOneWidget);
  });
}
