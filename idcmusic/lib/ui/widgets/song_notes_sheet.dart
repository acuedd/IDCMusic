import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/song_notes_model.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Hoja "Mis notas" de una canción: valoración, tono, voz y nota libre.
class SongNotesSheet extends StatefulWidget {
  final Song song;
  const SongNotesSheet({super.key, required this.song});

  static Future<void> show(BuildContext context, Song song) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.isDark(context) ? AppPalette.surface : AppPalette.surfaceLight,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SongNotesSheet(song: song),
    );
  }

  @override
  State<SongNotesSheet> createState() => _SongNotesSheetState();
}

class _SongNotesSheetState extends State<SongNotesSheet> {
  late final SongNote? _initial = context.read<SongNotesModel>().noteFor(widget.song.songid);
  late int? _rating = _initial?.rating;
  late String? _voice = _initial?.voice;
  late final _key = TextEditingController(text: _initial?.key ?? '');
  late final _text = TextEditingController(text: _initial?.text ?? '');

  @override
  void dispose() {
    _key.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final model = context.read<SongNotesModel>();
    final nav = Navigator.of(context);
    await model.save(SongNote(
      songId: SongNotesModel.idOf(widget.song.songid),
      rating: _rating,
      key: _key.text.trim(),
      voice: _voice,
      text: _text.text.trim(),
      updatedAt: DateTime.now(),
    ));
    nav.pop();
  }

  Future<void> _clear() async {
    final model = context.read<SongNotesModel>();
    final nav = Navigator.of(context);
    await model.remove(widget.song.songid);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    final accent = Theme.of(context).colorScheme.secondary;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Mis notas', style: Theme.of(context).textTheme.titleLarge),
            Text(widget.song.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: muted)),
            const SizedBox(height: 16),
            Text('Valoración', style: TextStyle(color: muted, fontSize: 12)),
            Row(children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  tooltip: '$i ${i == 1 ? 'estrella' : 'estrellas'}',
                  onPressed: () => setState(() => _rating = _rating == i ? null : i),
                  icon: Icon((_rating ?? 0) >= i ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: (_rating ?? 0) >= i ? accent : muted),
                ),
            ]),
            const SizedBox(height: 8),
            TextField(
              controller: _key,
              maxLength: 12,
              decoration: const InputDecoration(labelText: 'Tono', hintText: 'Re, Fa#m…', isDense: true),
            ),
            Text('Voz que canto', style: TextStyle(color: muted, fontSize: 12)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final v in songVoices)
                ChoiceChip(
                  label: Text(v),
                  selected: _voice == v,
                  onSelected: (sel) => setState(() => _voice = sel ? v : null),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              minLines: 2,
              maxLines: 5,
              maxLength: 500,
              decoration: const InputDecoration(labelText: 'Nota', alignLabelWithHint: true, border: OutlineInputBorder()),
            ),
            Row(children: [
              if (_initial != null) TextButton(onPressed: _clear, child: const Text('Borrar notas')),
              const Spacer(),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _save, child: const Text('Guardar')),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Estrellas pequeñas con la valoración de [song], o nada si no tiene.
/// Sin [SongNotesModel] en el árbol (tests sueltos) no muestra nada.
class SongRatingStars extends StatelessWidget {
  final Song song;
  const SongRatingStars({super.key, required this.song});

  @override
  Widget build(BuildContext context) {
    int? rating;
    try {
      rating = context.select<SongNotesModel, int?>((m) => m.noteFor(song.songid)?.rating);
    } on ProviderNotFoundException {
      return const SizedBox.shrink();
    }
    if (rating == null) return const SizedBox.shrink();
    final color = Theme.of(context).colorScheme.secondary;
    return Semantics(
      label: 'Valoración: $rating de 5',
      child: ExcludeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < rating; i++) Icon(Icons.star_rounded, size: 12, color: color),
        ]),
      ),
    );
  }
}

/// Tarjeta «Mis notas» del reproductor, a la vista como la de la letra: sin
/// notas invita a crearlas; con notas muestra estrellas, tono, voz y el
/// apunte. Tocarla abre [SongNotesSheet].
class SongNotesCard extends StatelessWidget {
  final Song song;
  const SongNotesCard({super.key, required this.song});

  @override
  Widget build(BuildContext context) {
    final note = context.select<SongNotesModel, SongNote?>((m) => m.noteFor(song.songid));
    final surface = AppPalette.surface2Of(context);
    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final has = note != null &&
        (note.rating != null || note.key.trim().isNotEmpty || note.voice != null || note.text.trim().isNotEmpty);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Material(
        color: surface,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => SongNotesSheet.show(context, song),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.edit_note_rounded, size: 20, color: accent),
                    const SizedBox(width: 8),
                    Text('Mis notas',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: muted)),
                    const Spacer(),
                    Icon(has ? Icons.edit_outlined : Icons.add_rounded, size: 18, color: muted),
                  ],
                ),
                const SizedBox(height: 12),
                if (!has) ...[
                  Text('Guarda el tono, la voz que cantas y tu valoración de esta canción.',
                      style: TextStyle(fontSize: 14, height: 1.4, color: muted)),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_circle_outline_rounded, size: 18, color: accent),
                      const SizedBox(width: 6),
                      Text('Agregar notas', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: accent)),
                    ],
                  ),
                ] else ...[
                  if (note.rating != null)
                    Row(
                      children: [
                        for (var i = 1; i <= 5; i++)
                          Icon(i <= note.rating! ? Icons.star_rounded : Icons.star_outline_rounded,
                              size: 22, color: i <= note.rating! ? accent : muted),
                      ],
                    ),
                  if (note.key.trim().isNotEmpty || note.voice != null) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (note.key.trim().isNotEmpty) _Tag(label: 'Tono', value: note.key.trim()),
                        if (note.voice != null) _Tag(label: 'Voz', value: note.voice!),
                      ],
                    ),
                  ],
                  if (note.text.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(note.text.trim(),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14.5, height: 1.45, color: onSurface)),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Editar notas', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: accent)),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded, size: 18, color: accent),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final String value;
  const _Tag({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final accent = AppPalette.accentOnOf(context);
    final muted = AppPalette.mutedOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text.rich(TextSpan(children: [
        TextSpan(text: '$label  ', style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w600)),
        TextSpan(text: value, style: TextStyle(fontSize: 13, color: accent, fontWeight: FontWeight.w800)),
      ])),
    );
  }
}
