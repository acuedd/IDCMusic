import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/next_track_prefetcher.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';

/// Precarga de la letra siguiente con las descargas a la vista: una pista
/// descargada ya trajo la suya y no se vuelve a pedir.
NextTrackPrefetcher setUpNextTrackPrefetcher({
  required SongModel songs,
  required LyricsRepository lyrics,
  required DownloadModel downloads,
  required PrefetchPolicy policy,
}) =>
    NextTrackPrefetcher(
      songs: songs,
      lyrics: lyrics,
      policy: policy,
      cacheHas: (id) async =>
          downloads.isDownload(Song(songid: id)) || await lyrics.cache.read(id) != null,
    );
