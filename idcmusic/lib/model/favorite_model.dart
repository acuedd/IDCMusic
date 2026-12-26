import 'package:church_of_christ/config/storage_manager.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/provider/view_state_list_model.dart';
import 'package:flutter/material.dart';

const String kFavoriteList = 'kFavoriteList';

class FavoriteListModel extends ViewStateListModel<Song> {
  final FavoriteModel favoriteModel;

  FavoriteListModel({required this.favoriteModel});

  @override
  Future<Map<dynamic, dynamic>> loadData() async {
    await favoriteModel.load();
    setIdle();
    return {"valido": 1, "detalle": favoriteModel.favoriteSong};
  }
}

class FavoriteModel with ChangeNotifier {
  List<Song> _favoriteSong = [];
  List<Song> get favoriteSong => _favoriteSong;
  bool _loaded = false;

  /// `songid` de las favoritas, siempre a la par de la lista: hace que
  /// [isCollect] no la recorra en cada fila.
  final Set<String> _ids = {};
  void _rebuildIds() => _ids
    ..clear()
    ..addAll(_favoriteSong.map((s) => '${s.songid}'));

  /// Carga en curso, compartida: el coche y las pestañas la piden a la vez al
  /// arrancar y una segunda lectura pisaría lo que se marque entre medias.
  Future<void>? _loading;

  Future<void> load() => _loaded ? Future.value() : _loading ??= _read().whenComplete(() => _loading = null);

  Future<void> _read() async {
    final items = await StorageManager.readList(kFavoriteList);
    _favoriteSong = items.map(Song.fromJsonMap).toList();
    _rebuildIds();
    _loaded = true;
    notifyListeners();
  }

  void setFavorites(List<Song> favoriteSong) {
    _favoriteSong = favoriteSong;
    _rebuildIds();
    notifyListeners();
  }

  void collect(Song song) {
    final key = '${song.songid}';
    if (_ids.remove(key)) {
      _favoriteSong.removeWhere((s) => '${s.songid}' == key);
    } else {
      _ids.add(key);
      _favoriteSong.add(song);
    }
    saveData();
    notifyListeners();
  }

  Future<void> saveData() =>
      StorageManager.writeList(kFavoriteList, _favoriteSong.map((s) => s.toJson()).toList());

  bool isCollect(Song newSong) => isCollectId('${newSong.songid}');
  bool isCollectId(String songId) => _ids.contains(songId);
}
