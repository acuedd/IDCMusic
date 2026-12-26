import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/devotional_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

const _months = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', //
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

/// «Mis devocionales»: los mensajes del día marcados con el marcador, por mes.
class SavedMessagesPage extends StatelessWidget {
  const SavedMessagesPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const SavedMessagesPage()));

  static String _monthLabel(String day) {
    final d = parseDayKey(day);
    return d == null ? 'SIN FECHA' : '${_months[d.month - 1].toUpperCase()} ${d.year}';
  }

  /// Cabeceras de mes ([String]) y guardados en el orden en que se listan.
  static List<Object> _entries(List<SavedMessage> saved) {
    final out = <Object>[];
    String? month;
    for (final s in saved) {
      final label = _monthLabel(s.day);
      if (label != month) out.add(label);
      month = label;
      out.add(s);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<DailyMessageModel>();
    final songs = context.select<HomeModel?, List<Song>>((h) => h?.catalog.songs ?? const []);
    final muted = AppPalette.mutedOf(context);
    final entries = _entries(model.saved);
    final songIds = {for (final s in model.saved) s.songId};
    final songById = {
      for (final song in songs)
        if (songIds.contains('${song.songid}')) '${song.songid}': song,
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Mis devocionales')),
      body: ReadableWidth(child: entries.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text('Guarda un devocional con el marcador',
                    textAlign: TextAlign.center, style: TextStyle(color: muted)),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 16),
              itemCount: entries.length,
              itemBuilder: (context, i) => switch (entries[i]) {
                final SavedMessage s => _SavedRow(model: model, saved: s, song: songById[s.songId]),
                final header => Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
                    child: Text('$header',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: muted)),
                  ),
              },
            )),
    );
  }
}

class _SavedRow extends StatelessWidget {
  final DailyMessageModel model;
  final SavedMessage saved;
  final Song? song;
  const _SavedRow({required this.model, required this.saved, required this.song});

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    final day = parseDayKey(saved.day);
    final song = this.song;
    final date = day == null ? saved.day : '${day.day} ${_months[day.month - 1].substring(0, 3)}';
    return Dismissible(
      key: ValueKey('saved-${saved.key}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: Colors.redAccent.withAlpha(140),
        child: const Icon(Icons.bookmark_remove_outlined, color: Colors.white),
      ),
      onDismissed: (_) {
        Haptics.medium();
        model.remove(saved);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: const Text('Devocional quitado de guardados'),
            action: SnackBarAction(label: 'Deshacer', onPressed: () => model.restore(saved)),
          ));
      },
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
        leading: song == null
            ? null
            : CoverArt(imageUrl: song.pic, label: song.title ?? '', seed: song.songid, size: 48, radius: 10),
        title: Text('$date · ${saved.source}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: muted)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(saved.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 15,
                  height: 1.3,
                  fontStyle: FontStyle.italic,
                  color: AppPalette.isDark(context) ? AppPalette.text : AppPalette.textLight)),
        ),
        trailing: Icon(Icons.chevron_right, color: muted),
        onTap: () => DevotionalPage.open(context, day: day),
      ),
    );
  }
}
