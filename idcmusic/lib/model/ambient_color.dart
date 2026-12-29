import 'dart:async';

import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:flutter/material.dart';

/// Color dominante de la portada que suena, para la luz ambiental del estilo
/// Vidrio. Se calcula fuera del `build` y una vez por portada; en Clásico o en
/// gama baja ni se lee la portada.
class AmbientColor extends ChangeNotifier {
  final PerformanceModel _performance;
  final ThemeModel _theme;
  final Future<Color?> Function(String url) _extractor;

  /// Colores ya calculados en esta sesión. Los fallos no se guardan: la misma
  /// portada se reintenta la próxima vez que suene.
  final _byCover = <String, Color>{};
  final _inProgress = <String>{};
  late final StreamSubscription<Song> _sub;

  /// Portada de la canción que suena; `null` si no tiene una remota.
  String? _cover;

  /// Último color resuelto. El de la portada anterior sigue hasta que llega el
  /// nuevo, para que la luz no parpadee al acento entre canciones.
  Color? _color;
  late bool _active;
  bool _disposed = false;

  AmbientColor({
    required SongModel songs,
    required PerformanceModel performance,
    required ThemeModel theme,
    Future<Color?> Function(String url)? extractor,
  })  : _performance = performance,
        _theme = theme,
        _extractor = extractor ?? _fromCover {
    _sub = songs.songStarted.listen(_onSong);
    _performance.addListener(_onSettings);
    _theme.addListener(_onSettings);
    _active = _shouldRun;
  }

  static Future<Color?> _fromCover(String url) async {
    final scheme = await ColorScheme.fromImageProvider(provider: ResizeImage(Utils.coverProvider(url), width: 48));
    return scheme.primary;
  }

  /// `null`: usar el color de acento.
  Color? get color => _active ? _color : null;

  bool get _shouldRun =>
      _theme.visualStyle == VisualStyle.glass && _performance.tier != PerformanceTier.low;

  void _onSong(Song song) {
    final pic = song.pic;
    _cover = pic != null && pic.startsWith('http') ? pic : null;
    _resolve();
  }

  void _onSettings() {
    if (_shouldRun == _active) return;
    _active = _shouldRun;
    if (_color != null) notifyListeners();
    _resolve();
  }

  Future<void> _resolve() async {
    if (!_active) return;
    final cover = _cover;
    if (cover == null) return _show(null);
    final known = _byCover[cover];
    if (known != null) return _show(known);
    if (!_inProgress.add(cover)) return;
    Color? found;
    try {
      found = await _extractor(cover);
    } catch (e) {
      debugPrint('AmbientColor: sin color para $cover ($e)');
    }
    _inProgress.remove(cover);
    if (found != null) _byCover[cover] = found;
    // Mientras se calculaba pudo empezar otra canción.
    if (!_disposed && cover == _cover) _show(found);
  }

  void _show(Color? value) {
    if (value == _color) return;
    _color = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub.cancel();
    _performance.removeListener(_onSettings);
    _theme.removeListener(_onSettings);
    super.dispose();
  }
}
