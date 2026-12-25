import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('TC-012: sin app.mode es clásico; setMode(rehearsal) guarda y notifica', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final m = AppModeModel(prefs: prefs);
    expect(m.mode, AppMode.classic);
    var notified = 0;
    m.addListener(() => notified++);
    await m.setMode(AppMode.rehearsal);
    expect(prefs.getString('app.mode'), 'rehearsal');
    expect(notified, 1);
    expect(AppModeModel(prefs: prefs).mode, AppMode.rehearsal);
    await m.setMode(AppMode.rehearsal);
    expect(notified, 1, reason: 'mismo modo: sin aviso');
  });

  test('un valor desconocido en app.mode cae en clásico', () async {
    SharedPreferences.setMockInitialValues({'app.mode': 'otro'});
    expect(AppModeModel(prefs: await SharedPreferences.getInstance()).mode, AppMode.classic);
  });
}
