import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/song_model.dart';

extension HistoryListen on HistoryModel {
  /// Reproducción que cuenta: empieza la canción y suena [time].
  Future<void> listen(Song song, [Duration time = const Duration(seconds: 30)]) async {
    await record(song);
    await addListened(song, time);
  }
}
