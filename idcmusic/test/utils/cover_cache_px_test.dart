import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });

  Future<int> coverPx(WidgetTester tester, {PerformanceModel? model, int? max}) async {
    late int px;
    final page = Builder(builder: (context) {
      px = Utils.coverCachePx(context, 400, max: max);
      return const SizedBox();
    });
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(devicePixelRatio: 3),
      child: model == null ? page : ChangeNotifierProvider.value(value: model, child: page),
    ));
    return px;
  }

  testWidgets('TC-015: en modo ligero la portada se queda en 720 px', (tester) async {
    final model = PerformanceModel()..setMode(PerformanceMode.light);
    expect(await coverPx(tester, model: model), 720);
    expect(await coverPx(tester, model: model, max: 100), 100, reason: 'un tope explícito manda');
  });

  testWidgets('TC-015: sin PerformanceModel vale el tope de siempre', (tester) async {
    expect(await coverPx(tester), 1200);
  });
}
