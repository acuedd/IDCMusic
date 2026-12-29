import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/rehearsal_progress_model.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

String _fmt(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Secciones guardadas del canto: tocar aplica el bucle; mantener pulsado
/// abre el menú (dominada en la voz elegida, borrar). Una dominada lleva ✓.
class ChoralSectionChips extends StatelessWidget {
  final ChoralPracticeModel model;
  const ChoralSectionChips({super.key, required this.model});

  Future<void> _menu(BuildContext context, Section s, RehearsalProgressModel? progress, bool mastered) async {
    Haptics.medium();
    final m = model;
    final action = await showGlassSheet<String>(
      context,
      builder: (ctx) => SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (progress != null)
            ListTile(
              leading: Icon(mastered ? Icons.remove_done : Icons.done_all),
              title: Text(mastered ? 'Quitar dominada' : 'Marcar como dominada'),
              subtitle: Text('${s.name} · ${m.current.voice}'),
              onTap: () => Navigator.of(ctx).pop('mastered'),
            ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: const Text('Borrar sección'),
            onTap: () => Navigator.of(ctx).pop('delete'),
          ),
        ]),
      ),
    );
    if (action == 'mastered') {
      await progress?.setSectionMastered(m.song.key, m.current.voice, s.name, !mastered);
    } else if (action == 'delete') {
      await m.deleteSection(s);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = model;
    final progress = context.watch<RehearsalProgressModel?>();
    return Wrap(spacing: 8, runSpacing: 4, children: [
      for (final s in m.sections)
        Builder(builder: (context) {
          final mastered = progress?.isMastered(m.song.key, m.current.voice, s.name) ?? false;
          return Tooltip(
            message: 'Mantén pulsado para más opciones',
            child: GestureDetector(
              onLongPress: () => _menu(context, s, progress, mastered),
              child: ChoiceChip(
                label: Text('${mastered ? '✓ ' : ''}${s.name} · ${_fmt(s.start)}'),
                selected: m.loopA == s.start && m.loopB == s.end,
                onSelected: (_) => m.applySection(s),
              ),
            ),
          );
        }),
    ]);
  }
}
