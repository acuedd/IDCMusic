import 'package:church_of_christ/utils/daily_messages.dart';
import 'package:church_of_christ/utils/daily_messages_phrases.dart';
import 'package:church_of_christ/utils/daily_messages_verses.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // TC-007
  test('son 560 mensajes, versículos y después frases, sin textos repetidos', () {
    expect(kDailyMessages, hasLength(560));
    expect(kDailyMessages, orderedEquals([...kVerseMessages, ...kPhraseMessages]));
    expect(kVerseMessages.every((m) => m.isVerse), isTrue);
    expect(kPhraseMessages.any((m) => m.isVerse), isFalse);
    expect({for (final m in kDailyMessages) m.text}, hasLength(560));
  });
}
