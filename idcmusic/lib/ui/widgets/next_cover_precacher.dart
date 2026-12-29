import 'dart:async';

import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/widgets/player_framed_cover.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Decodifica la portada de la siguiente pista en cuanto empieza a sonar una,
/// si el nivel de rendimiento lo permite: el cambio de canto no paga ese tirón.
/// Se monta una vez para toda la app y no pinta nada.
class NextCoverPrecacher extends StatefulWidget {
  final Widget child;
  final Future<void> Function(ImageProvider image, BuildContext context) precache;

  const NextCoverPrecacher({super.key, required this.child, Future<void> Function(ImageProvider, BuildContext)? precache})
      : precache = precache ?? _precacheQuietly;

  static Future<void> _precacheQuietly(ImageProvider image, BuildContext context) =>
      precacheImage(image, context, onError: (_, __) {});

  @override
  State<NextCoverPrecacher> createState() => _NextCoverPrecacherState();
}

class _NextCoverPrecacherState extends State<NextCoverPrecacher> {
  /// Pistas cuya portada ya se pidió en esta sesión, con su ancho.
  final _requested = <String>{};
  StreamSubscription<Song>? _sub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final allowed = Provider.of<PerformanceModel>(context).profile.precacheNextCover;
    if (!allowed) {
      _sub?.cancel();
      _sub = null;
    } else {
      final songs = context.read<SongModel>();
      _sub ??= songs.songStarted.listen((_) => _precacheNext(songs.nextSongOrNull));
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _precacheNext(Song? next) {
    final url = next?.pic;
    if (!mounted || next == null || url == null || !url.startsWith('http')) return;
    // El mismo ancho y ajuste que la portada elegida (PlayerHero o
    // PlayerFramedCover): así comparten la entrada de caché.
    final window = MediaQuery.sizeOf(context);
    final framed = context.read<ThemeModel?>()?.coverStyle == CoverStyle.framed;
    final width = Utils.coverCachePx(context, framed ? PlayerFramedCover.maxSide(window) : window.width);
    if (!_requested.add('${next.songid}@$width')) return;
    final image = ResizeImage(Utils.coverProvider(url), width: width, policy: ResizeImagePolicy.fit);
    unawaited(widget.precache(image, context).catchError((Object _) {}));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
