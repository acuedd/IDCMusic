import 'dart:io';
import 'dart:ui' as ui;

import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/sheet_music_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/page/rehearsal/sheet_music_page.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _hint = 'Pellizca para ampliar · toca dos veces para ajustar al ancho';

void main() {
  late Directory dir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    dir = Directory.systemTemp.createTempSync('partitura');
  });

  tearDown(() => dir.deleteSync(recursive: true));

  /// Una hoja blanca de [width] × [height] en un archivo.
  Future<String> sheetFile(WidgetTester tester, int width, int height) async {
    final bytes = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.white, BlendMode.src);
      final image = await recorder.endRecording().toImage(width, height);
      return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
    });
    final file = File('${dir.path}/hoja.png')..writeAsBytesSync(bytes!);
    return file.path;
  }

  Future<void> pump(WidgetTester tester, String path, {bool dark = false, double textScale = 1}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final theme = ThemeModel()
      ..switchTheme(useDarkMode: dark)
      ..setVisualStyle(VisualStyle.glass);
    final sheet =
        SheetMusic(songKey: 'c:101', path: path, kind: SheetKind.image, name: 'a.png', addedAt: DateTime(2026));
    await tester.pumpWidget(ChangeNotifierProvider<ThemeModel>.value(
      value: theme,
      child: MaterialApp(
        theme: theme.themeData(),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
        home: SheetMusicPage(sheet: sheet, title: 'Cuán grande es Él'),
      ),
    ));
    // Leer y decodificar el archivo alterna trabajo real y fotogramas.
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
  }

  Matrix4 zoom(WidgetTester tester) =>
      tester.widget<InteractiveViewer>(find.byType(InteractiveViewer)).transformationController!.value;

  Future<void> doubleTap(WidgetTester tester) async {
    final center = tester.getCenter(find.byType(InteractiveViewer));
    await tester.tapAt(center);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(center);
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('TC-008 se ven el título y la pista, que se va con el doble toque', (tester) async {
    await pump(tester, await sheetFile(tester, 200, 800));
    expect(find.text('Cuán grande es Él'), findsOneWidget);
    expect(find.text('Partitura'), findsOneWidget);
    expect(find.text(_hint), findsOneWidget);
    // Oscura también con el tema claro.
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, const Color(0xFF0E0C11));
    expect(AppPalette.isDark(tester.element(find.byType(GlassTitleBar))), isTrue);

    await doubleTap(tester);
    expect(find.text(_hint), findsNothing);
  });

  testWidgets('TC-008 el doble toque alterna entre el ancho completo y el tamaño inicial', (tester) async {
    await pump(tester, await sheetFile(tester, 200, 800));
    final before = tester.getRect(find.byType(RawImage));
    expect(before.top, greaterThanOrEqualTo(tester.getRect(find.byType(GlassTitleBar)).bottom - 0.5));
    expect(before.width, lessThan(390));

    await doubleTap(tester);
    final fitted = tester.getRect(find.byType(RawImage));
    expect(fitted.left, closeTo(0, 0.5));
    expect(fitted.width, closeTo(390, 0.5));
    expect(fitted.top, closeTo(before.top, 0.5), reason: 'empieza por el primer pentagrama');

    await doubleTap(tester);
    expect(zoom(tester), Matrix4.identity());
  });

  testWidgets('pellizcar amplía y quita la pista', (tester) async {
    await pump(tester, await sheetFile(tester, 300, 400));
    final center = tester.getCenter(find.byType(InteractiveViewer));
    final a = await tester.startGesture(center - const Offset(30, 0));
    final b = await tester.startGesture(center + const Offset(30, 0));
    await a.moveBy(const Offset(-60, 0));
    await b.moveBy(const Offset(60, 0));
    await tester.pump();
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(zoom(tester).getMaxScaleOnAxis(), greaterThan(1.2));
    expect(find.text(_hint), findsNothing);
  });

  testWidgets('si la hoja ya ocupa el ancho, un doble toque tras pellizcar vuelve al inicio', (tester) async {
    await pump(tester, await sheetFile(tester, 600, 800));
    final before = tester.getRect(find.byType(RawImage));
    expect(before.width, closeTo(390, 0.5));
    final center = tester.getCenter(find.byType(InteractiveViewer));
    final a = await tester.startGesture(center - const Offset(30, 0));
    final b = await tester.startGesture(center + const Offset(30, 0));
    await a.moveBy(const Offset(-60, 0));
    await b.moveBy(const Offset(60, 0));
    await tester.pump();
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(zoom(tester).getMaxScaleOnAxis(), greaterThan(1.2));

    await doubleTap(tester);
    expect(zoom(tester), Matrix4.identity());
    expect(tester.getRect(find.byType(RawImage)), before);
  });

  testWidgets('una hoja más pequeña que la pantalla también se ajusta al ancho y vuelve', (tester) async {
    await pump(tester, await sheetFile(tester, 200, 150));
    final before = tester.getRect(find.byType(RawImage));
    expect(before.size, const Size(200, 150));

    await doubleTap(tester);
    final fitted = tester.getRect(find.byType(RawImage));
    expect(fitted.left, closeTo(0, 0.5));
    expect(fitted.width, closeTo(390, 0.5));
    expect(fitted.center.dy, closeTo(before.center.dy, 0.5), reason: 'cabe entera: sigue centrada');

    await doubleTap(tester);
    expect(zoom(tester), Matrix4.identity());
  });

  testWidgets('una hoja pequeña que ampliada no cabe empieza por el primer renglón', (tester) async {
    await pump(tester, await sheetFile(tester, 100, 300));
    await doubleTap(tester);
    final fitted = tester.getRect(find.byType(RawImage));
    expect(fitted.width, closeTo(390, 0.5));
    expect(fitted.top, closeTo(tester.getRect(find.byType(GlassTitleBar)).bottom + 8, 0.5));
  });

  testWidgets('TC-009 si la imagen no abre lo dice y no hay pista', (tester) async {
    await pump(tester, '/no/existe.png');
    expect(find.text('No se pudo abrir la imagen'), findsOneWidget);
    expect(find.text(_hint), findsNothing);
  });

  testWidgets('con la letra al doble la barra no tapa la hoja', (tester) async {
    await pump(tester, await sheetFile(tester, 200, 800), textScale: 2);
    expect(tester.getRect(find.byType(RawImage)).top,
        greaterThanOrEqualTo(tester.getRect(find.byType(GlassTitleBar)).bottom - 0.5));
  });
}
