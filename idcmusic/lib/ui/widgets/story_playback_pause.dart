import 'dart:async';

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/app_share.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

/// Recuerda si el usuario canceló la hoja de compartir del sistema, dato que
/// los servicios del estado no devuelven.
class StoryShareOutcome {
  bool dismissed = false;

  Future<void> send(ShareParams params) async {
    final result = await AppShare.share(params);
    // «unavailable» (la plataforma no lo sabe) se toma como compartido.
    dismissed = result.status == ShareResultStatus.dismissed;
  }
}

/// Pausa el canto principal mientras la hoja «Compartir como estado» está
/// abierta y lo reanuda si se cierra sin compartir.
///
/// Regla única: mientras suena la preescucha manda la hoja, y el canto que
/// intente sonar (al terminar de cargar o desde la notificación) se pausa. Sin
/// preescucha, si el usuario lo reanuda se respeta y al cerrar no se toca.
///
/// Guarda el modelo y no el `BuildContext`, porque la decisión puede llegar
/// con la hoja ya cerrada. Sin [SongModel] en el árbol no hace nada.
class StoryPlaybackPause {
  StoryPlaybackPause(BuildContext context, {required this.isPreviewing}) {
    try {
      _model = context.read<SongModel>();
    } on ProviderNotFoundException {
      return;
    }
    final model = _model!;
    _hadSleepTimer = model.hasSleepTimer;
    _loading = !model.isPlaying && model.isBuffering;
    model.addListener(check);
    if (model.isPlaying) _pause();
  }

  /// Tope para que el motor confirme la pausa tras cerrar; pasado este tiempo
  /// se deja el canto como esté.
  static const confirmTimeout = Duration(seconds: 2);

  final bool Function() isPreviewing;
  SongModel? _model;

  /// El canto que se pausó aquí; `null` si no hay nada que reanudar.
  Object? _pausedKey;

  /// Si el motor ya informó de la pausa pedida: hasta entonces `isPlaying`
  /// sigue diciendo que suena.
  bool _confirmed = true;

  /// El canto cargaba al abrir la hoja: se pausa en cuanto empiece.
  bool _loading = false;
  bool _hadSleepTimer = false;
  bool _sharing = false, _shared = false, _closed = false;
  Timer? _confirmTimer;

  Object? get _currentKey {
    final song = _model?.currentSongOrNull;
    return song?.songid ?? song?.url;
  }

  void _pause() {
    _pausedKey = _currentKey;
    _confirmed = false;
    _loading = false;
    _model!.pause();
  }

  /// Aplica la regla al estado actual; se llama con cada aviso del modelo y
  /// al arrancar la preescucha.
  void check() {
    final model = _model;
    if (model == null) return;
    if (!model.isPlaying) {
      _confirmed = true;
      if (_confirmTimer != null) {
        _confirmTimer!.cancel();
        _confirmTimer = null;
        scheduleMicrotask(_resume);
      }
      return;
    }
    if (!_confirmed) return;
    if (_loading || (!_closed && isPreviewing())) {
      _pause();
    } else {
      _pausedKey = null; // lo reanudó el usuario
    }
  }

  /// Ejecuta [action] (crear y compartir). Si la hoja se cierra entretanto,
  /// la reanudación espera a su resultado.
  Future<void> share(Future<void> Function() action, StoryShareOutcome? outcome) async {
    _sharing = true;
    try {
      await action();
      _shared = !(outcome?.dismissed ?? false);
    } finally {
      _sharing = false;
      if (_closed) _finish();
    }
  }

  /// La hoja se cerró.
  void close() {
    _closed = true;
    if (!_sharing) _finish();
  }

  /// Se difiere porque [close] llega desde `dispose`, donde [SongModel] no
  /// puede avisar a sus oyentes.
  void _finish() => scheduleMicrotask(_resume);

  void _resume() {
    final model = _model;
    if (model == null) return;
    final timerExpired = _hadSleepTimer && !model.hasSleepTimer;
    if (_shared || timerExpired || _pausedKey == null || _pausedKey != _currentKey) return _detach();
    if (model.isPlaying) {
      // La pausa aún no se confirma y play() alterna: pausaría otra vez.
      _confirmTimer = Timer(confirmTimeout, _detach);
      return;
    }
    _detach();
    model.play();
  }

  void _detach() {
    _confirmTimer?.cancel();
    _confirmTimer = null;
    _model?.removeListener(check);
    _model = null;
  }
}
