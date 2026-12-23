import 'dart:async';
import 'dart:math';

import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/provider/view_state_refresh_list_model.dart';
import 'package:church_of_christ/service/base_repository.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';

export 'package:just_audio/just_audio.dart' show LoopMode;

class AlbumListModel extends ViewStateRefreshListModel<Song> {
  final String? input;

  AlbumListModel({this.input});

  @override
  Future<Map<dynamic, dynamic>> loadData({int? pageNum}) async {
    return await BaseRepository.fetchShongList(idCollection: input);
  }
}

class AuthorsListModel extends ViewStateRefreshListModel<Song> {
  final String? input;

  AuthorsListModel({this.input});

  @override
  Future<Map<dynamic, dynamic>> loadData({int? pageNum}) async {
    return await BaseRepository.fetchShongList(idAuthor: input);
  }
}

class SongListModel extends ViewStateRefreshListModel<Song> {
  final String? input;
  final bool recently;

  SongListModel({this.input, this.recently = false});

  @override
  Future<Map<dynamic, dynamic>> loadData({int? pageNum}) async {
    return await BaseRepository.fetchShongList(
        titleResource: input, recently: recently ? "Y" : "N");
  }
}

/// Estado del reproductor compartido por toda la app, sobre `just_audio`.
///
/// Sustituye a `assets_audio_player`: la cola se arma con [setSongs] y se abre
/// con [open]; los controles son [playOrPause], [next], [previous], [seek],
/// [playAt] y [toggleLoop]. La UI escucha los streams del [player].
class SongModel with ChangeNotifier {
  SongModel({Future<void>? ready}) : _ready = ready ?? Future.value() {
    _subs.add(player.currentIndexStream.listen((i) {
      if (i != null && i != _currentSongIndex && i < _songs.length) {
        _currentSongIndex = i;
        notifyListeners();
      }
    }));
    _subs.add(player.playingStream.listen((_) => notifyListeners()));
    _subs.add(player.loopModeStream.listen((_) => notifyListeners()));
    // Una pista que no carga (404, sin red) no debe dejar el reproductor
    // trabado: se avisa y se pasa a la siguiente si la hay.
    _subs.add(player.errorStream.listen((e) {
      debugPrint('SongModel: error de reproducción: $e');
      _lastError = _describe(e);
      notifyListeners();
      if (player.hasNext) player.seekToNext();
    }));
  }

  final AudioPlayer player = AudioPlayer();
  final Future<void> _ready;
  final List<StreamSubscription> _subs = [];

  String? _lastError;
  String? get lastError => _lastError;
  void clearError() {
    _lastError = null;
    notifyListeners();
  }

  String? _url;
  String? get url => _url;
  void setUrl(String url) {
    _url = url;
    notifyListeners();
  }

  // ---- cola ---------------------------------------------------------------

  List<Song> _songs = [];
  List<AudioSource> _sources = [];

  List<Song> get songs => _songs;
  int get length => _songs.length;
  bool get hasSongs => _songs.isNotEmpty;

  int _currentSongIndex = 0;
  int get currentSongIndex => _currentSongIndex;
  int get songNumber => _currentSongIndex + 1;
  Song get currentSong => _songs[_currentSongIndex];
  Song? get currentSongOrNull => hasSongs ? _songs[_currentSongIndex] : null;

  void setCurrentIndex(int index) {
    _currentSongIndex = index;
    notifyListeners();
  }

  int get randomIndex => _songs.isEmpty ? 0 : Random().nextInt(_songs.length);

  void setSongs(List<Song> songs, BuildContext context) {
    final downloads = Provider.of<DownloadModel>(context, listen: false);
    _songs = List.of(songs);
    _sources = songs.map((s) => _source(s, downloads)).toList();
    if (_currentSongIndex >= _songs.length) _currentSongIndex = 0;
    notifyListeners();
  }

  void addSongs(List<Song> songs, BuildContext context) {
    final downloads = Provider.of<DownloadModel>(context, listen: false);
    _songs.addAll(songs);
    _sources.addAll(songs.map((s) => _source(s, downloads)));
    notifyListeners();
  }

  AudioSource _source(Song s, DownloadModel downloads) {
    final tag = MediaItem(
      id: '${s.songid}',
      title: s.title ?? '',
      artist: s.author,
      album: s.name_collection?.toString(),
      artUri: (s.pic ?? '').isNotEmpty ? Uri.tryParse(s.pic!) : null,
    );
    final local = downloads.localPathFor(s);
    if (local != null) return AudioSource.file(local, tag: tag);
    return AudioSource.uri(Uri.parse(s.url ?? ''), tag: tag);
  }

  // ---- control -----------------------------------------------------------

  bool get isPlaying =>
      player.playing && player.processingState != ProcessingState.completed;

  LoopMode get loopMode => player.loopMode;

  /// Abre la cola actual en [startIndex] (o el índice actual) y reproduce.
  Future<void> open({int? startIndex, bool autoPlay = true}) async {
    if (_sources.isEmpty) return;
    if (startIndex != null) _currentSongIndex = startIndex;
    _lastError = null;
    await _ready;
    try {
      await player.setAudioSources(_sources,
          initialIndex: _currentSongIndex.clamp(0, _sources.length - 1), preload: true);
    } catch (e) {
      _lastError = _describe(e);
      notifyListeners();
      return;
    }
    if (autoPlay) unawaited(player.play());
    notifyListeners();
  }

  Future<void> playOrPause() => isPlaying ? player.pause() : player.play();
  Future<void> play() => player.play();
  Future<void> pause() => player.pause();
  Future<void> stop() => player.stop();
  Future<void> seek(Duration position) => player.seek(position);

  Future<void> playAt(int index) async {
    if (index < 0 || index >= _sources.length) return;
    _currentSongIndex = index;
    await player.seek(Duration.zero, index: index);
    unawaited(player.play());
    notifyListeners();
  }

  /// Compatibilidad con el código anterior (`playlistPlayAtIndex`).
  void playNowIndex() => playAt(_currentSongIndex);

  Future<void> next() async {
    if (_isShuffle) return playAt(randomIndex);
    if (player.hasNext) await player.seekToNext();
  }

  Future<void> previous() async {
    if (player.position > const Duration(seconds: 3) || !player.hasPrevious) {
      await player.seek(Duration.zero);
    } else {
      await player.seekToPrevious();
    }
  }

  /// off → all → one → off
  Future<void> toggleLoop() async {
    final nextMode = switch (player.loopMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    await player.setLoopMode(nextMode);
    notifyListeners();
  }

  /// Compatibilidad: antes `changeRepeat` alternaba el bucle.
  void changeRepeat() => toggleLoop();

  bool _isShuffle = false;
  bool get isShuffle => _isShuffle;
  void changeSuffle() {
    _isShuffle = !_isShuffle;
    notifyListeners();
  }

  // ---- estado de UI -------------------------------------------------------

  bool _showList = false;
  bool get showList => _showList;
  void setShowList(bool showList) {
    _showList = showList;
    notifyListeners();
  }

  bool _playNow = false;
  bool get playNow => _playNow;
  void setPlayNow(bool playNow) => _playNow = playNow;

  bool changeSomething = false;
  void setBoolChangeSomething(bool changed) {
    changeSomething = changed;
    notifyListeners();
  }

  static String _describe(Object e) {
    final text = e.toString();
    final http = RegExp(r'Response code:\s*(\d{3})').firstMatch(text);
    if (http != null) {
      final code = http.group(1)!;
      if (code == '404') return 'El archivo no existe en el servidor (404)';
      return 'El servidor respondió $code';
    }
    final t = text.toLowerCase();
    if (t.contains('unable to resolve host') || t.contains('unknownhost')) {
      return 'Sin conexión con el servidor';
    }
    if (t.contains('timeout') || t.contains('timed out')) return 'El servidor tardó demasiado';
    return 'No se pudo reproducir la canción';
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    player.dispose();
    super.dispose();
  }
}

class Song {
  String? type;
  String? link;
  dynamic songid;
  String? title;
  String? author;
  String? lrc;
  String? url;
  String? pic;
  String? ext;
  String? annotation1;
  String? annotation2;

  // ignore: non_constant_identifier_names
  dynamic name_collection;
  dynamic sourcetype;
  List<Tag> tags;

  Song({
    this.type,
    this.link,
    this.songid,
    this.title,
    this.author,
    this.lrc,
    this.url,
    this.pic,
    this.ext,
    this.annotation1,
    this.annotation2,
    this.name_collection,
    this.sourcetype,
    this.tags = const [],
  });

  Song.fromJsonMap(Map<dynamic, dynamic> map)
      : type = map["type"]?.toString(),
        link = map["link"]?.toString(),
        songid = map["songid"],
        title = map["title"]?.toString(),
        author = map["author"]?.toString(),
        lrc = map["lrc"]?.toString(),
        url = map["url"]?.toString(),
        pic = map["pic"]?.toString(),
        ext = map["ext"]?.toString(),
        annotation1 = map["has_annotation1"]?.toString(),
        annotation2 = map["has_annotation2"]?.toString(),
        name_collection = map["name_collection"],
        sourcetype = map["sourcetype"],
        tags = (map["tags"] is List)
            ? (map["tags"] as List).whereType<Map>().map(Tag.fromJson).toList()
            : const [];

  Map<String, dynamic> toJson() => {
        'type': type,
        'link': link,
        'songid': songid,
        'title': title,
        'author': author,
        'lrc': lrc,
        'url': url,
        'pic': pic,
        'ext': ext,
        'has_annotation1': annotation1,
        'has_annotation2': annotation2,
        'name_collection': name_collection,
        'sourcetype': sourcetype,
      };

  /// Dos canciones son la misma si tienen el mismo `songid`.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Song && songid != null && '${other.songid}' == '$songid');

  @override
  int get hashCode => '$songid'.hashCode;
}

class Tag {
  // ignore: non_constant_identifier_names
  dynamic id_tag;
  // ignore: non_constant_identifier_names
  dynamic name_tag;

  Tag({this.id_tag, this.name_tag});

  factory Tag.fromJson(Map<dynamic, dynamic> json) =>
      Tag(id_tag: json["id_tag"], name_tag: json["name_tag"]);
}
