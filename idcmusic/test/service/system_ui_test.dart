import 'dart:async';

import 'package:church_of_christ/service/system_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final modes = <SystemUiMode>[];
  late Future<void> Function() reply;

  // Se inyecta la llamada en lugar de falsear el canal: sin manejador, el
  // binding de tests responde null y en el dispositivo no responde nadie.
  SystemUi systemUi() => SystemUi(setMode: (mode) {
        modes.add(mode);
        return reply();
      });

  Future<void> noReply() => Completer<void>().future;

  setUp(() {
    modes.clear();
    reply = () async {};
  });

  test('TC-001: sin respuesta del canal, termina por tope y applied queda en false', () async {
    reply = noReply;
    final ui = systemUi();

    await ui.enableEdgeToEdge(timeout: const Duration(milliseconds: 100)).timeout(const Duration(seconds: 1));

    expect(modes, [SystemUiMode.edgeToEdge]);
    expect(ui.applied, isFalse);
  });

  test('TC-002: con respuesta, una sola llamada edgeToEdge y applied queda en true', () async {
    final ui = systemUi();

    await ui.enableEdgeToEdge();

    expect(modes, [SystemUiMode.edgeToEdge]);
    expect(ui.applied, isTrue);
  });

  test('TC-003: un error del canal no se relanza y applied queda en false', () async {
    for (final error in [MissingPluginException(), PlatformException(code: 'error')]) {
      reply = () async => throw error;
      final ui = systemUi();

      await ui.enableEdgeToEdge();

      expect(ui.applied, isFalse, reason: '$error');
    }
  });

  test('TC-004: sin respuesta inicial, el primer resumed reaplica el modo y el segundo no', () async {
    reply = noReply;
    final ui = systemUi();
    await ui.enableEdgeToEdge(timeout: const Duration(milliseconds: 10));

    ui.onLifecycle(AppLifecycleState.inactive);
    expect(modes, hasLength(1), reason: 'solo resumed indica que hay Activity');

    // Tampoco se responde a la segunda: el tope de una vez no depende de applied.
    ui.onLifecycle(AppLifecycleState.resumed);
    expect(modes, [SystemUiMode.edgeToEdge, SystemUiMode.edgeToEdge]);

    ui.onLifecycle(AppLifecycleState.resumed);
    expect(modes, hasLength(2));
  });

  test('TC-005: con respuesta inicial, resumed no genera otra llamada', () async {
    final ui = systemUi();
    await ui.enableEdgeToEdge();

    ui.onLifecycle(AppLifecycleState.resumed);

    expect(modes, hasLength(1));
  });
}
