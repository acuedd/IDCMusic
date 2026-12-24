import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Puente falso: cuenta refrescos y responde [pinnable] a `canPin`.
class FakeWidgetBridge implements WidgetBridge {
  FakeWidgetBridge({this.pinnable = false});
  final bool pinnable;
  int refreshes = 0;
  int canPinCalls = 0;
  int pinRequests = 0;

  @override
  Future<void> refresh() async => refreshes++;

  @override
  Future<bool> canPin() async {
    canPinCalls++;
    return pinnable;
  }

  @override
  Future<bool> requestPin() async {
    pinRequests++;
    return pinnable;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('TC-001: sin preferencia la mascota es voice y no se escribe nada', () async {
    SharedPreferences.setMockInitialValues({});
    final model = WidgetSettingsModel(bridge: FakeWidgetBridge());
    await model.load();
    expect(model.mascot, WidgetMascot.voice);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(kWidgetMascot), isFalse);
  });

  test('TC-002: una clave válida se lee y una desconocida cae a voice', () async {
    SharedPreferences.setMockInitialValues({kWidgetMascot: 'choir'});
    final choir = WidgetSettingsModel(bridge: FakeWidgetBridge());
    await choir.load();
    expect(choir.mascot, WidgetMascot.choir);

    SharedPreferences.setMockInitialValues({kWidgetMascot: 'dragon'});
    final unknown = WidgetSettingsModel(bridge: FakeWidgetBridge());
    await unknown.load();
    expect(unknown.mascot, WidgetMascot.voice);
  });

  test('TC-003: setMascot escribe, notifica y pide refresh una vez', () async {
    SharedPreferences.setMockInitialValues({});
    final bridge = FakeWidgetBridge();
    final model = WidgetSettingsModel(bridge: bridge);
    await model.load();
    var notified = 0;
    model.addListener(() => notified++);
    await model.setMascot(WidgetMascot.random);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(kWidgetMascot), 'random');
    expect(model.mascot, WidgetMascot.random);
    expect(bridge.refreshes, 1);
    expect(notified, 1);
  });

  test('fromKey cubre todas las claves y el nulo', () {
    for (final m in WidgetMascot.values) {
      expect(WidgetMascot.fromKey(m.key), m);
      expect(m.label, isNotEmpty);
      expect(m.description, isNotEmpty);
    }
    expect(WidgetMascot.fromKey(null), WidgetMascot.voice);
  });

  test('canPin se memoriza y requestPin delega en el puente', () async {
    final bridge = FakeWidgetBridge(pinnable: true);
    final model = WidgetSettingsModel(bridge: bridge);
    expect(await model.canPin(), isTrue);
    expect(await model.canPin(), isTrue);
    expect(bridge.canPinCalls, 1);
    expect(await model.requestPin(), isTrue);
    expect(bridge.pinRequests, 1);
  });
}
