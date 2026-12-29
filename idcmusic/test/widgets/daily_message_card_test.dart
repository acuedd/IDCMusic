import 'dart:io';

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/devotional_page.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:church_of_christ/ui/page/saved_messages_page.dart';
import 'package:church_of_christ/ui/widgets/daily_message_card.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;

void main() {
  final day = DateTime(2027, 6, 15);
  final songs = [Song(songid: 7, title: 'Canción del día', author: 'Coro')];

  Future<DailyMessageModel> pump(WidgetTester tester, {required bool enabled, DateTime? on, double textScale = 1}) async {
    SharedPreferences.setMockInitialValues({kDailyMessageEnabled: enabled});
    final model = DailyMessageModel(songs: () => songs);
    await tester.runAsync(model.load);
    await tester.pumpWidget(ChangeNotifierProvider<DailyMessageModel>.value(
      value: model,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: Scaffold(body: ListView(children: [DailyMessageCard(day: on ?? day)])),
      ),
    ));
    await tester.pump();
    return model;
  }

  testWidgets('con el ajuste encendido muestra el mensaje y la canción sugerida', (tester) async {
    final model = await pump(tester, enabled: true);
    final message = messageFor(day);
    expect(find.text('MENSAJE DE HOY'), findsOneWidget);
    expect(find.text(message.text), findsOneWidget);
    expect(find.text('Canción del día'), findsOneWidget);
    expect(find.byTooltip('Reproducir'), findsOneWidget);
    expect(find.byTooltip('Compartir mensaje'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Guardar mensaje'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(model.isSaved(message, day), isTrue);
    expect(find.byTooltip('Quitar de guardados'), findsOneWidget);
  });

  testWidgets('con el ajuste apagado no aparece', (tester) async {
    await pump(tester, enabled: false);
    expect(find.text('MENSAJE DE HOY'), findsNothing);
    expect(find.text(messageFor(day).text), findsNothing);
  });

  testWidgets('tocar el mensaje abre el devocional de ese día', (tester) async {
    // Un día pasado: la vista trata los futuros como hoy.
    final past = DateTime(2026, 6, 15);
    await pump(tester, enabled: true, on: past);
    await tester.tap(find.text(messageFor(past).text));
    await tester.pumpAndSettle();
    expect(find.byType(DevotionalPage), findsOneWidget);
    expect(find.text('LUNES · 15 JUN'), findsOneWidget);
  });

  testWidgets('mantener pulsado copia sin abrir el devocional', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await pump(tester, enabled: true);
    await tester.longPress(find.text(messageFor(day).text));
    await tester.pumpAndSettle();
    expect(copied, contains(messageFor(day).text));
    expect(find.byType(DevotionalPage), findsNothing);
  });

  testWidgets('«Leer devocional» aparece con cualquier mensaje', (tester) async {
    await pump(tester, enabled: true);
    expect(find.text('Leer devocional ›'), findsOneWidget);
    expect(find.text('Mis devocionales'), findsOneWidget);
  });

  for (final (width, scale) in [(320.0, 1.0), (360.0, 1.3), (320.0, 2.0)]) {
    testWidgets('a ${width.round()}dp ×$scale la cabecera cabe y el marcador guarda', (tester) async {
      tester.view.physicalSize = Size(width, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final model = await pump(tester, enabled: true, textScale: scale);
      expect(tester.takeException(), isNull);

      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('Guardar mensaje'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
      expect(model.isSaved(messageFor(day), day), isTrue);
    });
  }

  group('con Vidrio', () {
    late SongModel songModel;
    setUp(() => songModel = SongModel(engine: FakeEngine()));
    tearDown(() => songModel.dispose());

    Future<DailyMessageModel> pumpGlass(WidgetTester tester, {Size size = const Size(390, 844), double textScale = 1}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({kDailyMessageEnabled: true});
      StorageManager.sharedPreferences = await SharedPreferences.getInstance();
      StorageManager.documentsDirectory = Directory.systemTemp;
      StorageManager.temporaryDirectory = Directory.systemTemp;
      final theme = ThemeModel()..setVisualStyle(VisualStyle.glass);
      final model = DailyMessageModel(songs: () => songs);
      await tester.runAsync(model.load);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeModel>.value(value: theme),
          ChangeNotifierProvider<DailyMessageModel>.value(value: model),
          ChangeNotifierProvider<SongModel>.value(value: songModel),
          ChangeNotifierProvider<FavoriteModel>(create: (_) => FavoriteModel()),
          ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
          ChangeNotifierProvider<SongNotesModel>(create: (_) => SongNotesModel()),
        ],
        child: MaterialApp(
          theme: theme.themeData(),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
          home: Scaffold(body: ListView(children: [DailyMessageCard(day: day)])),
        ),
      ));
      await tester.pump();
      return model;
    }

    Future<void> save(WidgetTester tester) async {
      await tester.runAsync(() async {
        await tester.tap(find.byTooltip('Guardar mensaje'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
    }

    testWidgets('pantallas-contenido TC-003: conserva marcador, canto del día, compartir y devocional',
        (tester) async {
      final model = await pumpGlass(tester);
      expect(
          find.byWidgetPredicate((w) => w is GlassSurface && w.layer == GlassLayer.raised), findsOneWidget);
      await save(tester);
      expect(model.isSaved(messageFor(day), day), isTrue);
      expect(find.byTooltip('Compartir mensaje').hitTestable(), findsOneWidget);
      expect(find.text('Leer devocional ›').hitTestable(), findsOneWidget);

      await tester.tap(find.byTooltip('Reproducir'));
      await tester.pump();
      expect(songModel.songs.map((s) => s.songid), [7]);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(PlayPage), findsOneWidget);
      await songModel.stop();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 15));
    });

    testWidgets('«Mis devocionales» abre los mensajes guardados', (tester) async {
      await pumpGlass(tester);
      await tester.tap(find.text('Mis devocionales'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SavedMessagesPage), findsOneWidget);
    });

    for (final (size, scale) in [(const Size(320, 568), 1.0), (const Size(360, 640), 1.3), (const Size(320, 568), 2.0)]) {
      testWidgets('pantallas-contenido TC-004: a ${size.width.round()}×${size.height.round()} ×$scale cabe y guarda',
          (tester) async {
        final model = await pumpGlass(tester, size: size, textScale: scale);
        expect(tester.takeException(), isNull);
        await save(tester);
        expect(model.isSaved(messageFor(day), day), isTrue);
      });
    }
  });
}
