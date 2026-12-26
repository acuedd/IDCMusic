import 'package:church_of_christ/utils/daily_messages.dart';
import 'package:church_of_christ/utils/devotionals.dart';
import 'package:church_of_christ/utils/devotionals_themes.dart';
import 'package:flutter_test/flutter_test.dart';

int _words(String s) => s.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

void main() {
  // TC-001
  test('cada clave es la referencia de un mensaje y hay al menos 40', () {
    final sources = {for (final m in kDailyMessages) m.source};
    expect(kDevotionals.keys.where((k) => !sources.contains(k)), isEmpty);
    expect(kDevotionals.length, greaterThanOrEqualTo(40));
    expect(kDevotionals.containsKey(kOwnMessageSource), isFalse);
  });

  // TC-002
  test('reflexión de 50 a 120 palabras, oración de hasta 30 y palabras clave sin acentos', () {
    final all = [
      ...kDevotionals.entries,
      for (final t in kThemeDevotionals.entries)
        for (final d in t.value) MapEntry(t.key, d),
    ];
    for (final e in all) {
      final d = e.value;
      expect(_words(d.reflection), inInclusiveRange(50, 120), reason: e.key);
      expect(_words(d.prayer), inInclusiveRange(1, 30), reason: e.key);
      if (kDevotionals.containsKey(e.key)) expect(d.keywords.length, inInclusiveRange(1, 3), reason: e.key);
      expect(d.keywords.every(RegExp(r'^[a-z]+$').hasMatch), isTrue, reason: e.key);
      expect('${d.reflection} ${d.prayer}', isNot(contains('!')), reason: e.key);
    }
  });

  // TC-003
  test('un versículo curado usa su devocional y los demás el de su tema', () {
    final curated = kDailyMessages.firstWhere((m) => m.source == 'Salmos 23:1');
    expect(curated.devotional, same(kDevotionals['Salmos 23:1']));
    for (final m in kDailyMessages.where((m) => !kDevotionals.containsKey(m.source))) {
      expect(kThemeDevotionals[m.theme], contains(m.devotional), reason: m.text);
    }
  });

  test('cada tema tiene al menos 5 reflexiones y todas se usan', () {
    expect(kThemeDevotionals.keys, {...kThemeKeywords.keys, kGeneralTheme});
    final used = {for (final m in kDailyMessages) m.devotional};
    for (final e in kThemeDevotionals.entries) {
      expect(e.value.length, greaterThanOrEqualTo(5), reason: e.key);
      expect(used.containsAll(e.value), isTrue, reason: e.key);
    }
  });
}
