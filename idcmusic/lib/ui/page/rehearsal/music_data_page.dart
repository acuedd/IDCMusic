import 'dart:async';

import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/ui/page/rehearsal/metronome_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/music_data_editor.dart';
import 'package:church_of_christ/ui/page/rehearsal/vocal_monitor_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/bottom_action_bar.dart';
import 'package:church_of_christ/ui/widgets/empty_state.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/music_data_voices.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/ui/widgets/speed_pitch_controls.dart' show pitchLabel;
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Ficha «Datos musicales» de un canto. Si se abre desde la práctica coral
/// ([ChoralPracticeModel] en el árbol), muestra y hace sonar los datos
/// transpuestos según su tono; lo guardado no cambia.
class MusicDataPage extends StatefulWidget {
  final ChoralSong song;
  const MusicDataPage({super.key, required this.song});

  /// Abre la ficha y le pasa la práctica en curso, si la hay.
  static Future<void> open(BuildContext context, ChoralSong song) {
    final practice = context.read<ChoralPracticeModel?>();
    final page = MusicDataPage(song: song);
    return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => practice == null
          ? page
          : ChangeNotifierProvider<ChoralPracticeModel>.value(value: practice, child: page),
    ));
  }

  @override
  State<MusicDataPage> createState() => _MusicDataPageState();
}

class _MusicDataPageState extends State<MusicDataPage> {
  /// Se lee al empezar: en dispose ya no se puede consultar el árbol.
  late final TonePlayer _tones;

  @override
  void initState() {
    super.initState();
    _tones = context.read<TonePlayer>();
  }

  @override
  void dispose() {
    unawaited(_tones.stop());
    super.dispose();
  }

  void _listen(List<int> notes) => unawaited(_tones.playNotes(notes));

  /// Abre el monitor con la nota de [voice]. El tono que suene se calla: el
  /// micrófono lo tomaría por la voz.
  void _verify(String voice, int note, MusicalKey? key) {
    unawaited(_tones.stop());
    _openTool(context, VocalMonitorPage(target: note, voiceLabel: voice, tonality: key));
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<SongMusicDataModel>().dataFor(widget.song.key);
    final empty = data == null || data.isEmpty;
    // Sobre el fondo claro de Vidrio el acento no se lee bien.
    final onLightGlass = isGlass(context) && !AppPalette.isDark(context);
    final content = Column(children: [
      GlassTitleBar(title: 'Datos musicales', subtitle: widget.song.title, actions: [
        if (!empty)
          TextButton(
            style: onLightGlass
                ? TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface)
                : null,
            onPressed: _edit,
            child: const Text('Editar'),
          ),
      ]),
      Expanded(child: empty ? _empty() : _sheet(context, data)),
    ]);
    // Sobre la práctica, el mini reproductor sonaría encima de la mezcla.
    return context.read<ChoralPracticeModel?>() == null
        ? AmbientPage(child: content)
        : Scaffold(body: AmbientBackground(child: ReadableWidth(child: content)));
  }

  void _edit() => unawaited(MusicDataEditor.show(context, song: widget.song));

  Widget _empty() => EmptyState(
        icon: Icons.music_note_rounded,
        title: 'Aún no hay datos musicales',
        message: 'Anota la tonalidad, el tempo y la nota con la que empieza cada voz.',
        action: Column(mainAxisSize: MainAxisSize.min, children: [
          FilledButton(onPressed: _edit, child: const Text('Agregar datos')),
          const SizedBox(height: 8),
          const _MetronomeButton(),
        ]),
      );

  Widget _sheet(BuildContext context, SongMusicData data) {
    final semitones = context.select<ChoralPracticeModel?, int>((m) => m?.semitones ?? 0);
    // Un canto puede tener dos pistas con el mismo nombre de voz.
    final voices = {for (final t in widget.song.tracks) t.voice}.toList();
    final shown = data.transposed(semitones);
    final notes = shown.voiceNotes;
    final chord = [
      for (final voice in voices)
        if (notes[voice] case final int note when isPlayableNote(note)) note,
    ];
    return ActionBarBody(
      bar: BottomActionBar(
        primary: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          FilledButton.icon(
            onPressed: chord.isEmpty ? null : () => _listen(chord),
            icon: const Icon(Icons.graphic_eq_rounded),
            label: const Text('Escuchar el acorde inicial', textAlign: TextAlign.center),
          ),
          const SizedBox(height: 4),
          _MetronomeButton(bpm: data.bpm, meter: data.meter),
        ]),
      ),
      child: Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, AmbientPage.bottomPadding(context)),
          children: [
            _Summary(data: data, semitones: semitones, onListen: (note) => _listen([note])),
            const SettingsGroupTitle('Nota inicial por voz'),
            MusicDataVoices(
              voices: voices,
              data: data,
              semitones: semitones,
              onListen: (note) => _listen([note]),
              onVerify: (voice, note) => _verify(voice, note, shown.key),
            ),
          ],
        ),
      ),
    );
  }
}

/// Abre una herramienta sobre la ficha y le pasa la práctica en curso, si la
/// hay. Sobre ella, el mini reproductor sonaría encima de la mezcla: con
/// ShellScope la página no lo muestra, pero tampoco pinta su fondo.
void _openTool(BuildContext context, Widget page) {
  final practice = context.read<ChoralPracticeModel?>();
  unawaited(Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => practice == null
        ? page
        : ChangeNotifierProvider<ChoralPracticeModel>.value(
            value: practice,
            child: AmbientBackground(child: ShellScope(hostsMiniPlayer: true, child: page)),
          ),
  )));
}

/// Abre el metrónomo con el tempo y el compás del canto, y los nombra.
class _MetronomeButton extends StatelessWidget {
  final int? bpm;
  final TimeSignature? meter;
  const _MetronomeButton({this.bpm, this.meter});

  @override
  Widget build(BuildContext context) {
    final tempo = [bpm == null ? null : '$bpm BPM', meter?.label].nonNulls.join(' en ');
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 48),
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      onPressed: () => _openTool(context, MetronomePage(initialBpm: bpm, initialMeter: meter)),
      icon: const Icon(Icons.timer_outlined),
      label: Text(tempo.isEmpty ? 'Abrir metrónomo' : 'Abrir metrónomo · $tempo', textAlign: TextAlign.center),
    );
  }
}

/// Los cuatro datos del canto y, en la práctica, el tono.
class _Summary extends StatelessWidget {
  final SongMusicData data;
  final int semitones;
  final ValueChanged<int> onListen;
  const _Summary({required this.data, required this.semitones, required this.onListen});

  @override
  Widget build(BuildContext context) {
    final shown = data.transposed(semitones);
    final moved = semitones != 0;
    final start = shown.startNote, originalStart = data.startNote;
    return GlassSurface(
      layer: GlassLayer.raised,
      blur: false,
      borderRadius: BorderRadius.circular(26),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(children: [
        _DataRow('Tonalidad', value: shown.key?.label, original: moved ? data.key?.label : null),
        _DataRow(
          'Nota inicial',
          value: start == null ? null : noteName(start, key: shown.key),
          original: moved && originalStart != null ? noteName(originalStart, key: data.key) : null,
          trailing: ListenNoteButton(label: 'la nota inicial', note: start, onListen: onListen),
        ),
        _DataRow('Compás', value: data.meter?.label),
        _DataRow('Tempo', value: data.bpm == null ? null : '${data.bpm} BPM'),
        if (context.watch<ChoralPracticeModel?>() case final practice?) _PitchRow(practice),
      ]),
    );
  }
}

class _DataRow extends StatelessWidget {
  final String label;
  final String? value;
  final String? original;
  final Widget? trailing;
  _DataRow(this.label, {required this.value, this.original, this.trailing}) : super(key: ValueKey(label));

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(color: AppPalette.mutedOf(context)))),
          const SizedBox(width: 8),
          Flexible(child: MusicDataValue(value: value, original: original)),
          if (trailing case final trailing?) ...[const SizedBox(width: 4), trailing],
        ]),
      );
}

/// El tono de la práctica: el mismo que su control «Tono».
class _PitchRow extends StatelessWidget {
  final ChoralPracticeModel practice;
  const _PitchRow(this.practice);

  @override
  Widget build(BuildContext context) {
    final semitones = practice.semitones;
    VoidCallback? change(int step, {required bool atEnd}) => atEnd || !practice.pitchAvailable
        ? null
        : () {
            Haptics.select();
            unawaited(practice.setSemitones(practice.semitones + step));
          };
    return Row(children: [
      Text('Tono', style: TextStyle(color: AppPalette.mutedOf(context))),
      const Spacer(),
      IconButton(
        tooltip: 'Bajar un semitono',
        icon: const Icon(Icons.remove),
        onPressed: change(-1, atEnd: semitones <= ChoralPracticeModel.minSemitones),
      ),
      Flexible(
        flex: 4,
        child: Semantics(
          liveRegion: true,
          child: Text(pitchLabel(semitones),
              textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ),
      IconButton(
        tooltip: 'Subir un semitono',
        icon: const Icon(Icons.add),
        onPressed: change(1, atEnd: semitones >= ChoralPracticeModel.maxSemitones),
      ),
    ]);
  }
}
