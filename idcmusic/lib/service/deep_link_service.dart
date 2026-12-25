import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter/foundation.dart';

/// Destino de un enlace aceptado: una canción, una lista o un repertorio.
sealed class DeepLinkTarget {
  const DeepLinkTarget();
}

/// `https://acaplayer.info/s/<songid>`
class SongLink extends DeepLinkTarget {
  final String songId;
  const SongLink(this.songId);
}

/// `https://acaplayer.info/s/<id1>,<id2>,…?l=<nombre>`
class PlaylistLink extends DeepLinkTarget {
  final List<String> songIds;
  final String name;
  const PlaylistLink(this.songIds, this.name);
}

/// `https://acaplayer.info/s/<id1>,<id2>,…?l=<nombre>&r=1[&v=<voz>]`: los ids
/// son todas las voces de cada canto del repertorio.
class RepertoireLink extends DeepLinkTarget {
  final List<String> songIds;
  final String name;

  /// Voz sugerida, o null.
  final String? voice;
  const RepertoireLink(this.songIds, this.name, this.voice);
}

/// Enlaces para compartir una canción o una lista y abrirlas en la app.
///
/// Formato público: `https://acaplayer.info/s/<songid>` para una canción y
/// `https://acaplayer.info/s/<id1>,<id2>,…?l=<nombre>` para una lista (mismo
/// segmento `/s/`, así sirve la misma configuración de assetlinks). Android lo
/// abre en la app cuando el dominio publica `/.well-known/assetlinks.json`
/// (ver `tools/deeplink-web/`); si la app no está instalada, la web muestra
/// la canción y lleva a la tienda. El esquema `acaplayer://s/<songid>` es el
/// respaldo para pruebas y para abrir desde la propia web.
class DeepLinks {
  static const host = 'acaplayer.info';
  static const scheme = 'acaplayer';
  static const segment = 's';

  /// Parámetro con el nombre de la lista.
  static const nameParam = 'l';

  /// Máximo de canciones en un enlace de lista; más largo se rechaza.
  static const maxPlaylistIds = 200;

  /// Marca de repertorio (`r=1`) y voz sugerida (`v`).
  static const repertoireParam = 'r';
  static const voiceParam = 'v';

  /// Nombre cuando el enlace de lista no trae uno.
  static const defaultPlaylistName = 'Lista compartida';

  /// Enlace público de la canción, o `null` si no tiene id.
  static Uri? shareUri(Song s) {
    final id = _idOf(s);
    if (id == null) return null;
    return Uri.https(host, '/$segment/$id');
  }

  /// Enlace público de una lista, o `null` si no tiene canciones con id o
  /// supera [maxPlaylistIds].
  static Uri? playlistShareUri(Playlist p) {
    final ids = <String>[];
    for (final s in p.songs) {
      final id = _idOf(s);
      if (id != null && !ids.contains(id)) ids.add(id);
    }
    if (ids.isEmpty || ids.length > maxPlaylistIds) return null;
    return Uri.https(host, '/$segment/${ids.join(',')}', {nameParam: p.name});
  }

  /// Enlace público de un repertorio con las pistas de todas las voces de
  /// [songs] (en ese orden), o `null` si no hay pistas o pasan de
  /// [maxPlaylistIds].
  static Uri? repertoireShareUri(Repertoire r, List<ChoralSong> songs) {
    final ids = <String>[];
    for (final c in songs) {
      for (final s in c.songs) {
        final id = _idOf(s);
        if (id != null && !ids.contains(id)) ids.add(id);
      }
    }
    if (ids.isEmpty || ids.length > maxPlaylistIds) return null;
    final voice = r.voice?.trim() ?? '';
    return Uri.https(host, '/$segment/${ids.join(',')}', {
      nameParam: r.name,
      repertoireParam: '1',
      if (voice.isNotEmpty) voiceParam: voice,
    });
  }

  /// Destino de un enlace aceptado, o `null` si el enlace no es nuestro o no
  /// es válido.
  static DeepLinkTarget? parse(Uri uri) {
    final segs = uri.pathSegments.where((p) => p.isNotEmpty).toList();
    final isWeb = (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.toLowerCase() == host &&
        segs.length == 2 &&
        segs.first == segment;
    final isScheme = uri.scheme == scheme &&
        uri.host == segment &&
        segs.length == 1;
    final String raw;
    if (isWeb) {
      raw = segs[1];
    } else if (isScheme) {
      raw = segs[0];
    } else {
      return null;
    }
    final ids = <String>[];
    for (final part in raw.split(',')) {
      final id = part.trim();
      if (id.isNotEmpty && !ids.contains(id)) ids.add(id);
    }
    if (ids.isEmpty || ids.length > maxPlaylistIds) return null;
    final rawName = uri.queryParameters[nameParam];
    final isPlaylist = raw.contains(',') || rawName != null || uri.queryParameters[repertoireParam] == '1';
    if (!isPlaylist) return SongLink(ids.single);
    final name = PlaylistsModel.normalizeName(rawName ?? '') ?? defaultPlaylistName;
    if (uri.queryParameters[repertoireParam] == '1') {
      final voice = uri.queryParameters[voiceParam]?.trim() ?? '';
      return RepertoireLink(ids, name, voice.isEmpty ? null : voice);
    }
    return PlaylistLink(ids, name);
  }

  /// Id de canción de un enlace de canción, o `null` en cualquier otro caso.
  static String? songIdOf(Uri uri) {
    final t = parse(uri);
    return t is SongLink ? t.songId : null;
  }

  static String? _idOf(Song s) {
    final id = '${s.songid ?? ''}'.trim();
    return id.isEmpty || id == 'null' ? null : id;
  }

  /// Canciones del catálogo para [ids], en ese orden, omitiendo las que no
  /// están.
  static List<Song> songsFor(Catalog catalog, List<String> ids) {
    final byId = <String, Song>{};
    // Lista compartida explícita: se respeta tal cual, corales incluidas.
    for (final s in catalog.allSongs) {
      byId.putIfAbsent('${s.songid}'.trim(), () => s);
    }
    return [for (final id in ids) if (byId[id] != null) byId[id]!];
  }

  /// Cantos corales de un enlace de repertorio, en el orden del enlace
  /// (cada canto aparece una vez aunque traiga varias voces).
  static List<ChoralSong> repertoireFor(Catalog catalog, RepertoireLink link) {
    final byId = <String, ChoralSong>{};
    for (final c in ChoralSongs.group(catalog.choralSongs)) {
      for (final s in c.songs) {
        byId.putIfAbsent('${s.songid}'.trim(), () => c);
      }
    }
    final out = <ChoralSong>[];
    for (final id in link.songIds) {
      final c = byId[id];
      if (c != null && !out.any((e) => e.key == c.key)) out.add(c);
    }
    return out;
  }

  /// Canto y voz para un enlace a una pista Vox Estudio (se abre el modo
  /// práctica, no el reproductor); null si el id no es coral.
  static ({ChoralSong song, ChoralTrack track})? choralFor(Catalog catalog, String songId) {
    for (final s in catalog.choralSongs) {
      if ('${s.songid}'.trim() != songId) continue;
      final c = ChoralSongs.of(s, catalog.choralSongs);
      final t = c?.trackOf(s);
      return c == null || t == null ? null : (song: c, track: t);
    }
    return null;
  }

  /// Cola a reproducir para una canción del catálogo: su colección completa
  /// con la canción como pista inicial, o solo ella si no tiene colección.
  /// `null` si el id no está en el catálogo.
  static ({List<Song> queue, int index})? queueFor(Catalog catalog, String songId) {
    final song = catalog.songs.cast<Song?>().firstWhere(
          (s) => '${s!.songid}'.trim() == songId,
          orElse: () => null,
        );
    if (song == null) return null;
    final coll = '${song.name_collection ?? ''}'.trim().toLowerCase();
    final queue = coll.isEmpty
        ? <Song>[song]
        : catalog.songs
            .where((s) => '${s.name_collection ?? ''}'.trim().toLowerCase() == coll)
            .toList();
    final index = queue.indexWhere((s) => '${s.songid}'.trim() == songId);
    return (queue: queue, index: index < 0 ? 0 : index);
  }
}

/// Recibe los enlaces del sistema (arranque en frío y app ya abierta) y los
/// entrega cuando la UI principal está lista para reproducir.
class DeepLinkHandler {
  /// [initial] y [stream] permiten inyectar la fuente en tests; por defecto
  /// se usa `app_links`.
  DeepLinkHandler({Future<Uri?> Function()? initial, Stream<Uri>? stream})
      : _initial = initial,
        _stream = stream;

  final Future<Uri?> Function()? _initial;
  final Stream<Uri>? _stream;
  StreamSubscription<Uri>? _sub;
  DeepLinkTarget? _pending;
  Future<void> Function(DeepLinkTarget target)? _onTarget;

  /// Empieza a escuchar. Seguro de llamar una sola vez al arrancar.
  ///
  /// `uriLinkStream` de app_links ya incluye el enlace con el que se abrió la
  /// app, así que no se consulta además `getInitialLink`: hacerlo entregaba
  /// el mismo enlace dos veces y la segunda apertura interrumpía la primera.
  Future<void> start() async {
    if (_sub != null) return;
    try {
      final initial = await _initial?.call();
      if (initial != null) _receive(initial);
      final stream = _stream ?? AppLinks().uriLinkStream;
      _sub = stream.listen(_receive, onError: (Object e) {
        debugPrint('deep link: $e');
      });
    } catch (e) {
      debugPrint('deep link no disponible: $e');
    }
  }

  /// La pantalla principal registra qué hacer con una canción o una lista; si
  /// había un enlace esperando, se atiende al momento.
  void attach(Future<void> Function(DeepLinkTarget target) onTarget) {
    _onTarget = onTarget;
    _flush();
  }

  void detach() => _onTarget = null;

  Uri? _lastUri;
  DateTime? _lastAt;

  void _receive(Uri uri) {
    final target = DeepLinks.parse(uri);
    if (target == null) return;
    final now = DateTime.now();
    if (_lastUri == uri && _lastAt != null && now.difference(_lastAt!) < const Duration(seconds: 3)) {
      return; // el sistema repitió el mismo enlace
    }
    _lastUri = uri;
    _lastAt = now;
    _pending = target;
    _flush();
  }

  void _flush() {
    final target = _pending;
    final handler = _onTarget;
    if (target == null || handler == null) return;
    _pending = null;
    handler(target);
  }

  void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}
