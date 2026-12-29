import 'dart:async';

import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Pausa el canto principal mientras la hoja «Compartir como estado» está
/// abierta, para que no se cruce con la preescucha del fragmento.
///
/// Sin [SongModel] en el árbol no hace nada.
class StoryPlaybackPause {
  StoryPlaybackPause(BuildContext context) {
    try {
      final model = context.read<SongModel>();
      if (!model.isPlaying) return;
      _paused = model;
      model.pause();
    } on ProviderNotFoundException {
      return;
    }
  }

  /// El reproductor que se pausó aquí; `null` si no sonaba.
  SongModel? _paused;

  /// El estado se compartió: el canto se queda en pausa para no sonar encima
  /// de la app de destino.
  void keepPaused() => _paused = null;

  /// Reanuda el canto si se pausó aquí y nadie lo reanudó antes.
  ///
  /// Se difiere porque se llama desde `dispose`, donde [SongModel] no puede
  /// avisar a sus oyentes. `play()` alterna: si ya suena, lo pausaría.
  void release() {
    final model = _paused;
    _paused = null;
    if (model == null) return;
    scheduleMicrotask(() {
      if (!model.isPlaying) model.play();
    });
  }
}
