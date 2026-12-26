import 'dart:ui' show FrameTiming;

import 'package:church_of_christ/perf/frame_monitor.dart';
import 'package:flutter_test/flutter_test.dart';

FrameTiming frame(int totalUs) => FrameTiming(
      vsyncStart: 0,
      buildStart: 0,
      buildFinish: totalUs ~/ 2,
      rasterStart: totalUs ~/ 2,
      rasterFinish: totalUs,
      rasterFinishWallTime: totalUs,
      frameNumber: 1,
    );

/// [count] frames con [slow] lentos repartidos de forma pareja.
List<FrameTiming> frames(int count, int slow) =>
    [for (var i = 0; i < count; i++) frame((i + 1) * slow ~/ count > i * slow ~/ count ? 30000 : 8000)];

void main() {
  final start = DateTime(2026);
  late int janks;
  late FrameMonitor monitor;

  setUp(() {
    janks = 0;
    monitor = FrameMonitor(onJank: () => janks++);
  });

  /// Entrega los frames en lotes de 50, uno por segundo.
  void deliver(List<FrameTiming> all) {
    for (var i = 0; i < all.length; i += 50) {
      monitor.handle(all.sublist(i, i + 50), start.add(Duration(seconds: i ~/ 50)));
    }
  }

  test('TC-010: con un 30 % de frames lentos avisa exactamente una vez', () {
    deliver(frames(400, 120));
    expect(janks, 1);
    deliver(frames(400, 400));
    expect(janks, 1);
  });

  test('TC-010: con un 20 % no avisa', () {
    deliver(frames(400, 80));
    expect(janks, 0);
  });

  test('TC-010: con menos de 300 frames no avisa aunque todos sean lentos', () {
    deliver(frames(200, 200));
    expect(janks, 0);
  });

  test('justo el 25 % no es «más del 25 %», y 16,7 ms no es lento', () {
    deliver(frames(400, 100));
    deliver([for (var i = 0; i < 400; i++) frame(16700)]);
    expect(janks, 0);
  });

  test('pasada la ventana de 60 s deja de contar', () {
    monitor.handle(frames(200, 200), start);
    monitor.handle(frames(400, 400), start.add(const Duration(seconds: 61)));
    monitor.handle(frames(400, 400), start.add(const Duration(seconds: 62)));
    expect(janks, 0);
  });

  testWidgets('start y stop se pueden repetir sin fallar', (tester) async {
    monitor
      ..start()
      ..start()
      ..stop()
      ..stop();
  });
}
