import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/song_music_data.dart';
import 'package:church_of_christ/model/song_music_data_model.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/note_picker.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// Hoja para fijar o quitar los datos musicales de un canto. Edita siempre los
/// originales, sin el tono de la práctica.
class MusicDataEditor extends StatefulWidget {
  final ChoralSong song;
  final SongMusicData initial;
  const MusicDataEditor({super.key, required this.song, required this.initial});

  static Future<void> show(BuildContext context, {required ChoralSong song}) async {
    final model = context.read<SongMusicDataModel>();
    // Si aún se están leyendo, la hoja saldría vacía y guardar los borraría.
    await model.ready;
    if (!context.mounted) return;
    await showGlassSheet<void>(
      context,
      builder: (_) => MusicDataEditor(song: song, initial: model.dataFor(song.key) ?? const SongMusicData()),
    );
  }

  @override
  State<MusicDataEditor> createState() => _MusicDataEditorState();
}

class _MusicDataEditorState extends State<MusicDataEditor> {
  static const _startField = 'Nota inicial';

  late MusicalKey? _key = widget.initial.key;
  late bool _minor = _key?.minor ?? false;
  late int? _start = widget.initial.startNote;
  late TimeSignature? _meter = widget.initial.meter;
  late final _tempo = TextEditingController(text: widget.initial.bpm?.toString() ?? '');
  final _tempoFocus = FocusNode();
  String? _tempoError;

  /// Voces del canto, sin repetir, con su grupo.
  late final Map<String, VoiceGroup> _voices = {for (final t in widget.song.tracks) t.voice: t.voiceGroup};
  late final Map<String, int> _voiceNotes = {
    for (final voice in _voices.keys)
      if (widget.initial.voiceNotes[voice] case final int note) voice: note,
  };

  /// Campo con el selector de nota desplegado; solo uno a la vez.
  String? _open;
  bool _saving = false;

  @override
  void dispose() {
    _tempo.dispose();
    _tempoFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final text = _tempo.text.trim();
    final bpm = int.tryParse(text);
    if (text.isNotEmpty && (bpm == null || !SongMusicData.isValidBpm(bpm))) {
      setState(() => _tempoError = 'Entre ${SongMusicData.minBpm} y ${SongMusicData.maxBpm}');
      _tempoFocus.requestFocus();
      return;
    }
    _saving = true;
    final nav = Navigator.of(context);
    await context.read<SongMusicDataModel>().save(
        widget.song.key,
        SongMusicData(
            key: _key, startNote: _start, meter: _meter, bpm: bpm, voiceNotes: Map.unmodifiable(_voiceNotes)));
    if (mounted) nav.pop();
  }

  void _pick(VoidCallback change) {
    Haptics.select();
    setState(change);
  }

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Datos musicales', style: Theme.of(context).textTheme.titleLarge),
                Text(widget.song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppPalette.mutedOf(context))),
                const SizedBox(height: 8),
                _keyField(),
                _noteField(_startField, _start, (note) => _start = note, suggested: 60 + (_key?.tonic ?? 0)),
                _meterField(),
                _tempoField(),
                const SizedBox(height: 12),
                Text('Nota inicial por voz', style: Theme.of(context).textTheme.titleMedium),
                for (final MapEntry(key: voice, value: group) in _voices.entries)
                  _noteField(
                    voice,
                    _voiceNotes[voice],
                    (note) => note == null ? _voiceNotes.remove(voice) : _voiceNotes[voice] = note,
                    suggested: _suggestedFor(group),
                  ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: FilledButton(onPressed: _save, child: const Text('Guardar')),
          ),
        ],
      );

  Widget _keyField() => _Field(
        label: 'Tonalidad',
        value: _key?.label,
        onClear: _key == null ? null : () => _pick(() => _key = null),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, children: [
            for (final minor in [false, true])
              ChoiceChip(
                label: Text(minor ? 'Menor' : 'Mayor'),
                selected: _minor == minor,
                onSelected: (_) => _pick(() {
                  _minor = minor;
                  if (_key case final key?) _key = MusicalKey(key.tonic, minor: minor);
                }),
              ),
          ]),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (var tonic = 0; tonic < 12; tonic++)
              ChoiceChip(
                showCheckmark: false,
                label: Text(MusicalKey(tonic, minor: _minor).label.split(' ').first),
                selected: _key?.tonic == tonic,
                onSelected: (_) => _pick(() => _key = MusicalKey(tonic, minor: _minor)),
              ),
          ]),
        ]),
      );

  /// Nota que se elige con el selector; [suggested] es donde empieza.
  Widget _noteField(String label, int? note, void Function(int?) set, {required int suggested}) => _Field(
        label: label,
        value: note == null ? null : noteName(note, key: _key),
        onClear: note == null
            ? null
            : () => _pick(() {
                  set(null);
                  if (_open == label) _open = null;
                }),
        action: _open == label
            ? null
            : TextButton(
                onPressed: () => _pick(() {
                  if (note == null) set(suggested);
                  _open = label;
                }),
                child: Text(note == null ? 'Elegir' : 'Cambiar'),
              ),
        child: _open != label || note == null
            ? null
            : NotePicker(value: note, tonality: _key, onChanged: (value) => setState(() => set(value))),
      );

  Widget _meterField() => _Field(
        label: 'Compás',
        value: _meter?.label,
        showValue: false,
        onClear: _meter == null ? null : () => _pick(() => _meter = null),
        child: Wrap(spacing: 8, runSpacing: 4, children: [
          for (final meter in TimeSignature.values)
            ChoiceChip(
              showCheckmark: false,
              label: Text(meter.label),
              selected: _meter == meter,
              onSelected: (_) => _pick(() => _meter = meter),
            ),
        ]),
      );

  Widget _tempoField() => _Field(
        label: 'Tempo',
        value: _tempo.text,
        showValue: false,
        onClear: _tempo.text.isEmpty
            ? null
            : () => _pick(() {
                  _tempo.clear();
                  _tempoError = null;
                }),
        child: TextField(
          controller: _tempo,
          focusNode: _tempoFocus,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
          decoration: InputDecoration(
            hintText: '80',
            suffixText: 'BPM',
            errorText: _tempoError,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (_) => setState(() => _tempoError = null),
        ),
      );

  /// Una nota cómoda del registro de cada voz.
  static int _suggestedFor(VoiceGroup group) => switch (group) {
        VoiceGroup.soprano || VoiceGroup.melodia => 67,
        VoiceGroup.contralto || VoiceGroup.otra => 60,
        VoiceGroup.tenor => 55,
        VoiceGroup.baritono => 50,
        VoiceGroup.bajo => 48,
      };
}

/// Un campo: nombre, valor actual, «Quitar» si lo tiene y su control debajo.
class _Field extends StatelessWidget {
  final String label;
  final String? value;

  /// `false` si el control ya enseña el valor.
  final bool showValue;
  final VoidCallback? onClear;
  final Widget? action;
  final Widget? child;
  _Field(
      {required this.label,
      required this.value,
      this.showValue = true,
      required this.onClear,
      this.action,
      this.child})
      : super(key: ValueKey(label));

  @override
  Widget build(BuildContext context) {
    // Sobre el vidrio claro el acento no se lee bien como texto.
    final style = isGlass(context) && !AppPalette.isDark(context)
        ? TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.onSurface)
        : null;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Con el texto grande los botones bajan a su propia línea.
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: TextStyle(fontSize: 13, color: AppPalette.mutedOf(context))),
                if (showValue) Text(value ?? '—', style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
              TextButtonTheme(
                data: TextButtonThemeData(style: style),
                child: Wrap(children: [
                  if (action case final action?) action,
                  if (onClear case final onClear?)
                    TextButton(
                      onPressed: onClear,
                      child: Text('Quitar', semanticsLabel: 'Quitar ${label.toLowerCase()}'),
                    ),
                ]),
              ),
            ],
          ),
        ),
        if (child case final child?) child,
      ]),
    );
  }
}
