import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/acaplayer_audio_handler.dart';
import 'package:flutter/foundation.dart';

/// Conecta el corazón de Android Auto con las favoritas de la app. [queue] es
/// la cola actual, de donde sale la canción que el coche conoce solo por id.
///
/// Carga las favoritas al conectar: el coche puede preguntar por ellas antes
/// de que ninguna pantalla las haya leído. El futuro termina con esa carga.
Future<void> connectCarFavorites(
  AcaplayerAudioHandler handler,
  FavoriteModel favorites, {
  required List<Song> Function() queue,
}) async {
  handler.connectFavorites(
    isFavorite: favorites.isCollectId,
    changes: favorites,
    onToggle: (item) async {
      final i = queue().indexWhere((s) => '${s.songid}' == item.id);
      if (i < 0) return;
      final song = queue()[i];
      final shown = favorites.isCollect(song);
      await favorites.load();
      // Si la carga ya cambió el corazón que se veía al tocar, alternar otra
      // vez quitaría una favorita guardada que se quería marcar.
      if (favorites.isCollect(song) == shown) favorites.collect(song);
    },
  );
  try {
    await favorites.load();
  } catch (e) {
    debugPrint('favoritas no disponibles para el coche: $e');
  }
}
