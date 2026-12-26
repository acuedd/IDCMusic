import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/ui/page/tab/settings_page.dart';
import 'package:church_of_christ/ui/widgets/widget_mascot_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/song_model_test.dart' show FakeEngine;
import '../model/support_model_test.dart' show FakeCoffeeStore;
import '../model/widget_settings_model_test.dart' show FakeWidgetBridge;

/// Modelo que registra cada mascota pedida, además de guardarla.
class _RecordingModel extends WidgetSettingsModel {
  _RecordingModel(FakeWidgetBridge bridge) : super(bridge: bridge);
  final picked = <WidgetMascot>[];
  @override
  Future<void> setMascot(WidgetMascot mascot) {
    picked.add(mascot);
    return super.setMascot(mascot);
  }
}

void main() {
  late SongModel songModel;

  setUp(() async {
    SharedPreferences.setMockInitialValues({kWidgetMascot: 'emblem'});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    StorageManager.documentsDirectory = Directory.systemTemp;
    StorageManager.temporaryDirectory = Directory.systemTemp;
    songModel = SongModel(engine: FakeEngine());
  });

  tearDown(() => songModel.dispose());

  Future<void> pumpSettings(WidgetTester tester, WidgetSettingsModel model) async {
    tester.view.physicalSize = const Size(1080, 5000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeModel>(create: (_) => ThemeModel()),
        ChangeNotifierProvider<SongModel>.value(value: songModel),
        ChangeNotifierProvider<DownloadModel>(create: (_) => DownloadModel()),
        ChangeNotifierProvider<LocalSongsModel>(create: (_) => LocalSongsModel(pick: () async => [])),
        ChangeNotifierProvider<SupportModel>(create: (_) => SupportModel(store: FakeCoffeeStore())),
        ChangeNotifierProvider<HistoryModel>(create: (_) => HistoryModel()),
        ChangeNotifierProvider<WidgetSettingsModel>.value(value: model),
      ],
      child: MaterialApp(key: UniqueKey(), home: const SettingsPage()),
    ));
    await tester.tap(find.byKey(const ValueKey('settings-home')));
    await tester.pumpAndSettle();
  }

  testWidgets('TC-004: la fila «Mascota» muestra la elegida', (tester) async {
    final model = WidgetSettingsModel(bridge: FakeWidgetBridge());
    await tester.runAsync(model.load);
    await pumpSettings(tester, model);
    expect(find.text('WIDGET DE INICIO'), findsOneWidget);
    final row = find.ancestor(of: find.text('Mascota'), matching: find.byType(ListTile));
    expect(find.descendant(of: row, matching: find.text('El emblema')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TC-005: elegir en la hoja llama a setMascot y marca la opción', (tester) async {
    final model = _RecordingModel(FakeWidgetBridge());
    await tester.runAsync(model.load);
    await pumpSettings(tester, model);
    await tester.tap(find.text('Mascota'));
    await tester.pumpAndSettle();
    expect(find.text('Mascota del widget'), findsOneWidget);
    for (final m in WidgetMascot.values) {
      expect(find.text(m.description), findsOneWidget);
    }
    await tester.tap(find.text('Coro a capela'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pumpAndSettle();
    expect(model.picked, [WidgetMascot.choir]);
    expect(model.mascot, WidgetMascot.choir);
    final radio = tester.widget<RadioListTile<WidgetMascot>>(
        find.widgetWithText(RadioListTile<WidgetMascot>, 'Coro a capela'));
    expect(radio.groupValue, WidgetMascot.choir);
    expect(tester.state<MascotPreviewState>(find.byType(MascotPreview)).shown, WidgetMascot.choir);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TC-006: la vista previa avanza de fotograma y none no anima', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MascotPreview(mascot: WidgetMascot.voice)));
    MascotPreviewState state() => tester.state<MascotPreviewState>(find.byType(MascotPreview));
    expect(state().frame, 0);
    await tester.pump(const Duration(milliseconds: 450));
    expect(state().frame, 1);
    await tester.pump(const Duration(milliseconds: 1350));
    expect(state().frame, 0);

    await tester.pumpWidget(const MaterialApp(home: MascotPreview(mascot: WidgetMascot.none)));
    expect(state().frame, 0);
    await tester.pump(const Duration(milliseconds: 900));
    expect(state().frame, 0);
  });

  testWidgets('al azar recorre las tres mascotas, una por vuelta', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MascotPreview(mascot: WidgetMascot.random)));
    MascotPreviewState state() => tester.state<MascotPreviewState>(find.byType(MascotPreview));
    expect(state().shown, WidgetMascot.voice);
    await tester.pump(const Duration(milliseconds: 1800));
    expect(state().shown, WidgetMascot.emblem);
    await tester.pump(const Duration(milliseconds: 1800));
    expect(state().shown, WidgetMascot.choir);
    await tester.pump(const Duration(milliseconds: 1800));
    expect(state().shown, WidgetMascot.voice);
  });

  testWidgets('TC-009: «Agregar a la pantalla de inicio» solo si canPin y llama a requestPin',
      (tester) async {
    final yes = FakeWidgetBridge(pinnable: true);
    await pumpSettings(tester, WidgetSettingsModel(bridge: yes));
    expect(find.text('Agregar a la pantalla de inicio'), findsOneWidget);
    await tester.tap(find.text('Agregar a la pantalla de inicio'));
    await tester.pump();
    expect(yes.pinRequests, 1);

    final no = FakeWidgetBridge(pinnable: false);
    await pumpSettings(tester, WidgetSettingsModel(bridge: no));
    expect(find.text('Agregar a la pantalla de inicio'), findsNothing);
    expect(no.pinRequests, 0);
  });

  test('TC-004 MascotFrames.render: PNG de 260×260 con cuatro fotogramas distintos y esquinas transparentes', () async {
    final seen = <String>{};
    for (var frame = 0; frame < 4; frame++) {
      final png = await MascotFrames.render(WidgetMascot.voice, frame, 260);
      final image = (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
      expect([image.width, image.height], [260, 260]);
      final rgba = (await image.toByteData())!;
      expect(rgba.getUint8(3), 0, reason: 'la esquina queda fuera del recuadro redondeado');
      // Centro del borde superior: el fondo del recuadro, opaco.
      const top = (5 * 260 + 130) * 4;
      expect([for (var i = 0; i < 4; i++) rgba.getUint8(top + i)], [0x20, 0x1D, 0x23, 0xFF]);
      seen.add(base64Encode(rgba.buffer.asUint8List()));
    }
    expect(seen, hasLength(4));
  });
}
