import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/car/car_library.dart';
import 'package:flutter/foundation.dart';

/// Biblioteca del coche sobre los modelos reales de la app.
class AppCarSource implements CarLibrarySource {
  final FavoriteModel _favorites;
  final PlaylistsModel _playlists;
  final HistoryModel _history;
  final DownloadModel _downloads;
  final LocalSongsModel _local;
  final HomeModel _home;

  AppCarSource({
    required FavoriteModel favorites,
    required PlaylistsModel playlists,
    required HistoryModel history,
    required DownloadModel downloads,
    required LocalSongsModel local,
    required HomeModel home,
  })  : _favorites = favorites,
        _playlists = playlists,
        _history = history,
        _downloads = downloads,
        _local = local,
        _home = home;

  @override
  List<Song> get favorites => _favorites.favoriteSong;
  @override
  List<Playlist> get playlists => _playlists.playlists;
  @override
  List<HistoryEntry> get history => _history.entries;
  @override
  List<Song> get downloads => _downloads.downloadSong;
  @override
  List<Song> get localSongs => _local.songs;
  @override
  List<Song> get recentlyAdded => _home.songsRecently;
  @override
  Catalog get catalog => _home.catalog;

  @override
  Future<void> ensureCatalog() async {
    if (_home.hasData) return;
    try {
      await _home.ensureLoaded();
    } catch (e) {
      debugPrint('catálogo no disponible para el coche: $e');
    }
  }

  @override
  late final Listenable changes = Listenable.merge([_favorites, _playlists, _history, _downloads, _local, _home]);
}
