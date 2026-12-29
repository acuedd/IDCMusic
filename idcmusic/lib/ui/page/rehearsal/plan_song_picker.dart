import 'dart:convert';

import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/rehearsal_plans_model.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:flutter/material.dart';

/// Secciones guardadas de un canto (las de la práctica coral).
List<String> savedSectionNames(String songKey) {
  try {
    final raw = ChoralPrefs.prefs?.getString('${ChoralPracticeModel.kSectionsPrefix}$songKey');
    final list = raw == null ? null : jsonDecode(raw);
    if (list is! List) return const [];
    return [for (final s in list.map(Section.fromJson).whereType<Section>()) s.name];
  } catch (_) {
    return const [];
  }
}

/// Elige un ítem del plan en tres pasos: canto → voz → secciones guardadas
/// (opcional, solo si el canto tiene). Null si se cancela.
Future<PlanItem?> pickPlanItem(BuildContext context, List<ChoralSong> songs) async {
  final song = await showGlassSheet<ChoralSong>(
    context,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      builder: (ctx, scroll) => ListView(controller: scroll, children: [
        const ListTile(title: Text('Elige un canto', style: TextStyle(fontWeight: FontWeight.w700))),
        for (final s in songs)
          ListTile(
            title: Text(s.title),
            subtitle: Text('${s.tracks.length} voces'),
            onTap: () => Navigator.of(ctx).pop(s),
          ),
      ]),
    ),
  );
  if (song == null || !context.mounted) return null;
  final track = await showDialog<ChoralTrack>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('¿Qué voz vas a ensayar?'),
      children: [
        for (final t in song.tracks)
          SimpleDialogOption(onPressed: () => Navigator.of(ctx).pop(t), child: Text(t.voice)),
      ],
    ),
  );
  if (track == null || !context.mounted) return null;
  final names = savedSectionNames(song.key);
  if (names.isEmpty) return PlanItem(songKey: song.key, voice: track.voice);
  final chosen = <String>{};
  final sections = await showDialog<List<String>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Secciones a trabajar'),
        content: Wrap(spacing: 8, runSpacing: 4, children: [
          for (final n in names)
            FilterChip(
              label: Text(n),
              selected: chosen.contains(n),
              onSelected: (on) => setState(() => on ? chosen.add(n) : chosen.remove(n)),
            ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop([for (final n in names) if (chosen.contains(n)) n]),
            child: const Text('Agregar'),
          ),
        ],
      ),
    ),
  );
  if (sections == null) return null;
  return PlanItem(songKey: song.key, voice: track.voice, sections: sections);
}
