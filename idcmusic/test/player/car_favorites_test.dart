import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/acaplayer_audio_handler.dart';
import 'package:church_of_christ/player/car/car_favorites.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Song song(int id) => Song(songid: id, title: 'S$id', author: 'Coro', url: 'https://x/$id.mp3');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AcaplayerAudioHandler handler;
  late FavoriteModel favorites;
  final queue = [song(1), song(2)];

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      kFavoriteList: jsonEncode([song(1).toJson(), song(3).toJson()]),
    });
    StorageManager.sharedPreferences = await SharedPreferences.getInstance();
    handler = AcaplayerAudioHandler();
    favorites = FavoriteModel();
  });

  tearDown(() => handler.dispose());

  void playing(int id) => handler.mediaItem.add(MediaItem(id: '$id', title: 'S$id'));
  List<String> ids() => [for (final s in favorites.favoriteSong) '${s.songid}'];

  test('al conectar carga las favoritas guardadas sin abrir ninguna pantalla', () async {
    await connectCarFavorites(handler, favorites, queue: () => queue);
    expect(favorites.isCollectId('1'), isTrue);
    expect(favorites.isCollectId('2'), isFalse);
  });

  test('tocar el corazón alterna la canción actual y conserva las demás', () async {
    await connectCarFavorites(handler, favorites, queue: () => queue);
    playing(2);
    await handler.customAction('favorite');
    expect(ids(), ['1', '3', '2']);
    await handler.customAction('favorite');
    expect(ids(), ['1', '3']);
  });

  test('tocarlo antes de que termine la carga no quita una favorita guardada', () async {
    final loaded = connectCarFavorites(handler, favorites, queue: () => queue);
    playing(1);
    await handler.customAction('favorite');
    await loaded;
    expect(ids(), ['1', '3']);
  });

  test('marcar una nueva antes de que termine la carga no se pierde', () async {
    final loaded = connectCarFavorites(handler, favorites, queue: () => queue);
    playing(2);
    await handler.customAction('favorite');
    await loaded;
    expect(ids(), ['1', '3', '2']);
  });

  test('las cargas simultáneas leen y avisan una sola vez', () async {
    var notified = 0;
    favorites.addListener(() => notified++);
    await Future.wait([favorites.load(), favorites.load()]);
    expect(notified, 1);
  });

  test('una canción que ya no está en la cola se ignora', () async {
    await connectCarFavorites(handler, favorites, queue: () => queue);
    playing(9);
    await handler.customAction('favorite');
    expect(ids(), ['1', '3']);
  });
}
