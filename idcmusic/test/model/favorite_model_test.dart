import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
  });

  final a = Song(songid: 1, title: 'A');
  final b = Song(songid: 2, title: 'B');
  final c = Song(songid: 3, title: 'C');

  /// `isCollect` de a, b y c, comprobando que coincide con la lista.
  List<bool> state(FavoriteModel m) {
    final listed = m.favoriteSong.map((s) => '${s.songid}').toSet();
    final result = [a, b, c].map(m.isCollect).toList();
    expect(result, [a, b, c].map((s) => listed.contains('${s.songid}')).toList());
    return result;
  }

  test('TC-001 isCollect sigue a collect y setFavorites', () {
    final m = FavoriteModel();
    expect(state(m), [false, false, false]);
    m.collect(a);
    expect(state(m), [true, false, false]);
    m.collect(b);
    expect(state(m), [true, true, false]);
    m.collect(a);
    expect(state(m), [false, true, false]);
    m.setFavorites([c]);
    expect(state(m), [false, false, true]);
  });

  test('TC-001 isCollect coincide con la lista tras load', () async {
    final first = FavoriteModel()..collect(a);
    await first.saveData();
    final again = FavoriteModel();
    await again.load();
    expect(state(again), [true, false, false]);
  });
}
