import 'package:church_of_christ/config/performance_setup.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('gt.com.acuedd.idcmusic/device');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  test('el arranque lee la sonda y la caché de imágenes sigue al nivel', () async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    messenger.setMockMethodCallHandler(channel, (_) async => {'totalMemMb': 6000, 'processors': 6});
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      channel.setMethodCallHandler(null);
    });
    int entries() => PaintingBinding.instance.imageCache.maximumSize;

    final performance = await setUpPerformance();
    expect(performance.detected, PerformanceTier.high);
    expect(entries(), 400);
    performance.setMode(PerformanceMode.light);
    expect(entries(), 200);
    performance.setMode(PerformanceMode.auto);
    expect(entries(), 400);

    Future<void> power(bool low) => messenger.handlePlatformMessage(channel.name,
        channel.codec.encodeMethodCall(MethodCall('powerState', {'lowPower': low, 'thermal': 'nominal'})), (_) {});
    await power(true);
    expect(performance.tier, PerformanceTier.low, reason: 'modo de bajo consumo de iOS');
    await power(false);
    expect(performance.tier, PerformanceTier.high);
  });
}
