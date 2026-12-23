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

  Future<void> load() async {
    if (_loaded) return;
    final items = await StorageManager.readList(kFavoriteList);
    _favoriteSong = items.map(Song.fromJsonMap).toList();
    _loaded = true;
    notifyListeners();
  }

  void setFavorites(List<Song> favoriteSong) {
    _favoriteSong = favoriteSong;
    notifyListeners();
  }

  void collect(Song song) {
    if (isCollect(song)) {
      _favoriteSong.removeWhere((s) => '${s.songid}' == '${song.songid}');
    } else {
      _favoriteSong.add(song);
    }
    saveData();
    notifyListeners();
  }

  Future<void> saveData() =>
      StorageManager.writeList(kFavoriteList, _favoriteSong.map((s) => s.toJson()).toList());

  bool isCollect(Song newSong) =>
      _favoriteSong.any((s) => '${s.songid}' == '${newSong.songid}');
}
