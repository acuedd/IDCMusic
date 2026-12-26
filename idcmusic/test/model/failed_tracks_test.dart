import 'package:church_of_christ/model/failed_tracks.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late FailedTracks failed;

  setUp(() {
    now = DateTime(2026, 1, 1, 12);
    failed = FailedTracks(now: () => now);
  });

  test('una marca temporal caduca a los 5 minutos', () {
    failed.add('1');
    now = now.add(const Duration(minutes: 4, seconds: 59));
    expect(failed.isFailed('1'), isTrue);
    expect(failed.ids, {'1'});
    now = now.add(const Duration(seconds: 1));
    expect(failed.isFailed('1'), isFalse);
    expect(failed.ids, isEmpty);
  });

  test('una marca permanente no caduca', () {
    failed.add('1', permanent: true);
    now = now.add(const Duration(days: 30));
    expect(failed.isFailed('1'), isTrue);
  });

  test('clearTransient solo borra las temporales y dice si borró alguna', () {
    failed.add('1');
    failed.add('2', permanent: true);
    expect(failed.clearTransient(), isTrue);
    expect(failed.ids, {'2'});
    expect(failed.clearTransient(), isFalse);
  });

  test('remove dice si la pista había fallado, aunque la marca ya caducara', () {
    failed.add('1');
    now = now.add(const Duration(hours: 1));
    expect(failed.remove('1'), isTrue);
    expect(failed.remove('1'), isFalse);
  });

  test('clear lo olvida todo', () {
    failed.add('1', permanent: true);
    failed.clear();
    expect(failed.ids, isEmpty);
  });
}
