import 'package:church_of_christ/model/rehearsal_plans_model.dart';
import 'package:church_of_christ/model/rehearsal_progress_model.dart';
import 'package:church_of_christ/model/sheet_music_model.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/player/pitch/pitch_tracker.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

/// Providers del modo ensayo (planes, progreso, partituras…). Cada sub-spec
/// añade aquí los suyos para no tocar `main.dart`.
List<SingleChildWidget> rehearsalProviders() => <SingleChildWidget>[
      ChangeNotifierProvider<RehearsalProgressModel>(create: (_) => RehearsalProgressModel()),
      ChangeNotifierProvider<RehearsalPlansModel>(create: (_) => RehearsalPlansModel()),
      ChangeNotifierProvider<SheetMusicModel>(create: (_) => SheetMusicModel()),
      ChangeNotifierProvider<SongMusicDataModel>(create: (_) => SongMusicDataModel()),
      Provider<TonePlayer>(create: (_) => JustAudioTonePlayer(), dispose: (_, tones) => tones.dispose()),
      Provider<PitchTracker>(create: (_) => PitchTracker(), dispose: (_, tracker) => tracker.stop()),
    ];
