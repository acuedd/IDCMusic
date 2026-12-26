import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const lowSignals = DeviceSignals(totalMemMb: 2048, processors: 4, memoryClassMb: 128, sdk: 29);
const highSignals = DeviceSignals(totalMemMb: 8192, processors: 8, memoryClassMb: 512, sdk: 35);

void main() {
  late SharedPreferences prefs;
  late int cleared;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    cleared = 0;
  });

  PerformanceModel model([DeviceSignals? signals]) =>
      PerformanceModel(signals: signals, clearImages: () => cleared++);

  test('TC-005: con señales bajas arranca en automático, gama baja y guardada', () {
    final m = model(lowSignals);
    expect(m.mode, PerformanceMode.auto);
    expect(m.detected, PerformanceTier.low);
    expect(m.tier, PerformanceTier.low);
    expect(prefs.getString(PerformanceModel.kDetectedTier), 'low');
  });

  test('TC-006: «Completo» manda sobre lo detectado, se recuerda y no repite aviso', () {
    final m = model(lowSignals);
    var notified = 0;
    m.addListener(() => notified++);
    m.setMode(PerformanceMode.full);
    expect(m.tier, PerformanceTier.high);
    expect(notified, 1);
    expect(prefs.getString(PerformanceModel.kPerformanceMode), 'full');
    expect(model(lowSignals).mode, PerformanceMode.full);
    m.setMode(PerformanceMode.full);
    expect(notified, 1);
  });

  test('TC-007: «Ligero» fuerza el nivel bajo y un modo desconocido vuelve a automático', () async {
    final m = model(highSignals)..setMode(PerformanceMode.light);
    expect(m.detected, PerformanceTier.high);
    expect(m.tier, PerformanceTier.low);
    expect(m.profile.animations, isFalse);

    await prefs.setString(PerformanceModel.kPerformanceMode, 'turbo');
    expect(model(highSignals).mode, PerformanceMode.auto);
  });

  test('el aviso de reabrir solo aplica mientras el modo difiere del de arranque', () {
    final m = model(highSignals);
    expect(m.modeChanged, isFalse);
    m.setMode(PerformanceMode.light);
    expect(m.modeChanged, isTrue);
    m.setMode(PerformanceMode.auto);
    expect(m.modeChanged, isFalse);
  });

  test('TC-008: describeDetected en español', () {
    expect(model(const DeviceSignals(totalMemMb: 2048, processors: 4)).describeDetected(),
        'Gama baja · 2 GB · 4 núcleos');
    expect(model(const DeviceSignals()).describeDetected(), 'Sin datos del dispositivo');
  });

  test('describeDetected solo enseña los datos que explican el nivel', () {
    String of(DeviceSignals s) => describeTier(tierFor(s), s);
    expect(of(const DeviceSignals(totalMemMb: 3500, processors: 8, memoryClassMb: 256, sdk: 33)), 'Gama media · 3,5 GB');
    expect(of(highSignals), 'Gama alta');
    // Un teléfono «de 2 GB» informa algo menos: el sistema reserva una parte.
    expect(of(const DeviceSignals(totalMemMb: 1890, processors: 4)), 'Gama baja · 2 GB · 4 núcleos');
  });

  test('TC-011: el jank persiste; memoria y bajo consumo solo valen para la sesión', () {
    final m = model(highSignals);
    m.onJank();
    expect(m.detected, PerformanceTier.medium);
    expect(prefs.getString(PerformanceModel.kDetectedTier), 'medium');
    m.onMemoryPressure();
    expect(cleared, 1);
    expect(m.tier, PerformanceTier.low);
    expect(m.detected, PerformanceTier.medium);
    expect(prefs.getString(PerformanceModel.kDetectedTier), 'medium');
  });

  test('TC-011: el bajo consumo baja a gama baja mientras dura', () {
    final m = model(highSignals)..setLowPower(true);
    expect(m.tier, PerformanceTier.low);
    expect(m.detected, PerformanceTier.high);
    m.setLowPower(false);
    expect(m.tier, PerformanceTier.high);
    for (final t in ['serious', 'critical']) {
      m.setThermal(t);
      expect(m.tier, PerformanceTier.low, reason: t);
      m.setThermal('fair');
      expect(m.tier, PerformanceTier.high);
    }
    expect(prefs.getString(PerformanceModel.kDetectedTier), 'high');
  });

  test('un iPhone que arranca ya en bajo consumo empieza en gama baja', () {
    final m = model(const DeviceSignals(totalMemMb: 6000, processors: 6, lowPower: true, thermal: 'nominal'));
    expect(m.detected, PerformanceTier.high);
    expect(m.tier, PerformanceTier.low);
  });

  test('la rebaja por jank sobrevive al siguiente arranque aunque las señales digan gama alta', () {
    model(highSignals).onJank();
    expect(model(highSignals).detected, PerformanceTier.medium);
    expect(model(const DeviceSignals()).detected, PerformanceTier.medium, reason: 'la sonda no respondió');
    expect(model().detected, PerformanceTier.medium);
  });

  test('una copia de seguridad restaurada en otro teléfono no arrastra el nivel del anterior', () {
    model(lowSignals);
    expect(model(highSignals).detected, PerformanceTier.high);
    expect(prefs.getString(PerformanceModel.kDetectedTier), 'high');
  });

  test('una rebaja de sesión se olvida al reabrir', () {
    model(highSignals).onMemoryPressure();
    expect(model(highSignals).tier, PerformanceTier.high);
  });

  test('un nivel guardado desconocido se ignora', () async {
    await prefs.setString(PerformanceModel.kDetectedTier, 'ultra');
    expect(model().detected, PerformanceTier.high);
  });

  test('updateSignals recalcula el nivel cuando la sonda responde tarde', () {
    final m = model();
    var notified = 0;
    m.addListener(() => notified++);
    m.updateSignals(lowSignals);
    expect(m.detected, PerformanceTier.low);
    expect(notified, 1);
  });

  test('TC-012: en «Completo» ni el jank ni la memoria rebajan', () {
    final m = model(highSignals)..setMode(PerformanceMode.full);
    var notified = 0;
    m.addListener(() => notified++);
    m
      ..onJank()
      ..onMemoryPressure()
      ..setLowPower(true);
    expect(m.tier, PerformanceTier.high);
    expect(m.detected, PerformanceTier.high);
    expect(notified, 0);
    expect(cleared, 1, reason: 'vaciar la caché libera memoria sin cambiar el nivel');
  });
}
