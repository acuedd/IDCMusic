import 'package:church_of_christ/service/playback_controls_service.dart';
import 'package:church_of_christ/ui/widgets/playback_controls_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const channel = MethodChannel('test/playback_controls_tile');
  final calls = <String>[];
  Map<String, Object?> status = {};

  setUp(() {
    calls.clear();
    status = {};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return call.method == 'status' ? status : true;
    });
  });

  Widget app() => MaterialApp(
        home: Scaffold(
          body: PlaybackControlsTile(service: PlaybackControlsService(channel: channel, isAndroid: true)),
        ),
      );

  testWidgets('con notificaciones bloqueadas avisa y el botón abre los ajustes de la app', (tester) async {
    status = {'notificationsEnabled': false, 'channelBlocked': false, 'manufacturer': 'samsung'};
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('Controles de reproducción ocultos'), findsOneWidget);
    await tester.tap(find.text('Activar'));
    await tester.pump();
    expect(calls, ['status', 'openNotificationSettings']);
  });

  testWidgets('con la categoría bloqueada el botón abre esa categoría', (tester) async {
    status = {'notificationsEnabled': true, 'channelBlocked': true};
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.textContaining('categoría «Reproducción»'), findsOneWidget);
    await tester.tap(find.text('Activar'));
    await tester.pump();
    expect(calls.last, 'openChannelSettings');
  });

  testWidgets('en Samsung con todo activo abre la guía con la Now Bar', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    status = {'notificationsEnabled': true, 'channelBlocked': false, 'batteryUnrestricted': false, 'manufacturer': 'Samsung'};
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.text('Controles de reproducción'), findsOneWidget);
    expect(find.text('Activar'), findsNothing);
    await tester.tap(find.text('Controles de reproducción'));
    await tester.pumpAndSettle();

    expect(find.text('Now Bar'), findsOneWidget);
    expect(find.text('Batería'), findsNWidgets(2));
    await tester.tap(find.text('Notificaciones de la app'));
    await tester.pump();
    expect(calls.last, 'openChannelSettings');
    expect(tester.takeException(), isNull);
  });

  testWidgets('fuera de Samsung no menciona la Now Bar ni la batería si no hace falta', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    status = {'notificationsEnabled': true, 'batteryUnrestricted': true, 'manufacturer': 'Google'};
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Controles de reproducción'));
    await tester.pumpAndSettle();

    expect(find.text('Now Bar'), findsNothing);
    expect(find.text('Batería'), findsNothing);
  });
}
