import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('en web el modo es clásico aunque el ensayo esté guardado, y no se borra', () async {
    SharedPreferences.setMockInitialValues({AppModeModel.kAppMode: 'rehearsal'});
    final prefs = await SharedPreferences.getInstance();
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);

    final model = AppModeModel(prefs: prefs);
    expect(model.mode, AppMode.classic);
    expect(model.rehearsal, isFalse);
    expect(prefs.getString(AppModeModel.kAppMode), 'rehearsal');

    AppPlatform.debugIsWeb = null;
    expect(model.mode, AppMode.rehearsal);
  });
}
