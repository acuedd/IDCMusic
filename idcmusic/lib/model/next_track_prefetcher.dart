import 'dart:async';

import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:flutter/foundation.dart';

/// Deja guardada la letra de la siguiente pista en cuanto empieza a sonar una,
/// para que abrirla tras el cambio no espere a la red. Solo observa: ni toca
/// la reproducción ni avisa a la interfaz.
class NextTrackPrefetcher {
  final SongModel songs;
  final LyricsRepository lyrics;
  final PrefetchPolicy policy;
  final Future<bool> Function() _onWifi;
  final Future<bool> Function(String id) _cacheHas;

  /// Pistas ya resueltas en esta sesión, o con la petición en curso.
  final _requested = <String>{};
  StreamSubscription<Song>? _sub;

  /// [cacheHas] dice si ya no hace falta pedir la letra de una pista; por
  /// defecto, si está en la caché de [lyrics].
  NextTrackPrefetcher({
    required this.songs,
    required this.lyrics,
    required this.policy,
    Future<bool> Function()? onWifi,
    Future<bool> Function(String id)? cacheHas,
  })  : _onWifi = onWifi ?? DownloadModel.onWifiOrEthernet,
        _cacheHas = cacheHas ?? ((id) async => await lyrics.cache.read(id) != null) {
    if (policy != PrefetchPolicy.never) _sub = songs.songStarted.listen((_) => _prefetchNext());
  }

  Future<void> _prefetchNext() async {
    final next = songs.nextSongOrNull;
    if (next == null) return;
    final id = '${next.songid}';
    // Se apunta antes de esperar a nada: otro arranque mientras tanto no la repite.
    if (!_requested.add(id)) return;
    try {
      if (policy == PrefetchPolicy.wifiOnly && !await _onWifi()) {
        _requested.remove(id);
        return;
      }
      if (!await _cacheHas(id)) await lyrics.prefetch(id);
    } catch (e) {
      debugPrint('NextTrackPrefetcher: sin letra para $id ($e)');
    }
  }

  void dispose() => _sub?.cancel();
}
