import 'package:church_of_christ/model/search_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('push pone al principio, no repite y recorta a 10', () {
    var h = <String>[];
    for (var i = 0; i < 12; i++) {
      h = SearchHistory.push(h, 'consulta $i');
    }
    expect(h.length, 10);
    expect(h.first, 'consulta 11');
    h = SearchHistory.push(h, 'CONSULTA 5');
    expect(h.first, 'CONSULTA 5');
    expect(h.where((e) => e.toLowerCase() == 'consulta 5').length, 1);
    expect(SearchHistory.push(h, ' a '), same(h));
  });

  test('add, remove y clear persisten en kSearchHistory', () async {
    await SearchHistory.add('Aleluya');
    await SearchHistory.add('Gracia');
    expect(await SearchHistory.load(), ['Gracia', 'Aleluya']);
    expect(await SearchHistory.remove('Gracia'), ['Aleluya']);
    await SearchHistory.clear();
    expect(await SearchHistory.load(), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(kSearchHistory), isFalse);
  });
}
