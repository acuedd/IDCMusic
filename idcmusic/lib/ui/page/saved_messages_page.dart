import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/devotional_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/result_section.dart';
import 'package:church_of_christ/utils/group_by_month.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

const _monthNames = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', //
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

/// «Mis devocionales»: los mensajes del día marcados con el marcador, por mes.
class SavedMessagesPage extends StatelessWidget {
  const SavedMessagesPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const SavedMessagesPage()));

  /// Filas por panel: un mes con muchos guardados se parte en varios seguidos
  /// para montar solo los cercanos.
  static const _chunk = 20;

  /// Los guardados por mes, con su encabezado. Los de fecha ilegible, al final.
  static List<(String, List<SavedMessage>)> _months(List<SavedMessage> saved) {
    final dated = groupByMonth(saved.where((s) => parseDayKey(s.day) != null), (s) => parseDayKey(s.day)!);
    final undated = saved.where((s) => parseDayKey(s.day) == null).toList();
    return [
      for (final MapEntry(key: month, value: items) in dated.entries)
        ('${_monthNames[month.month - 1]} ${month.year}', items),
      if (undated.isNotEmpty) ('Sin fecha', undated),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<DailyMessageModel>();
    final songs = context.select<HomeModel?, List<Song>>((h) => h?.catalog.songs ?? const []);
    final saved = model.saved;
    final n = saved.length;
    final songIds = {for (final s in saved) s.songId};
    final songById = {
      for (final song in songs)
        if (songIds.contains('${song.songid}')) '${song.songid}': song,
    };
    _SavedRow row(SavedMessage s) => _SavedRow(model: model, saved: s, song: songById[s.songId]);
    final panels = <Widget>[
      for (final (label, items) in _months(saved)) ...[
        ResultSection(
            title: label, continues: items.length > _chunk, children: [for (final s in items.take(_chunk)) row(s)]),
        for (var i = _chunk; i < items.length; i += _chunk)
          ResultPanel(
              first: false,
              last: i + _chunk >= items.length,
              children: [for (final s in items.skip(i).take(_chunk)) row(s)]),
      ],
    ];
    return AmbientPage(
      child: Column(children: [
        GlassTitleBar(
            title: 'Mis devocionales', subtitle: n == 0 ? null : '$n ${n == 1 ? 'guardado' : 'guardados'}'),
        Expanded(
          child: Builder(
            builder: (context) => n == 0
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text('Guarda un devocional con el marcador',
                          textAlign: TextAlign.center, style: TextStyle(color: mutedOnAmbientOf(context))),
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.only(bottom: AmbientPage.bottomPadding(context)),
                    itemCount: panels.length,
                    itemBuilder: (_, i) => panels[i],
                  ),
          ),
        ),
      ]),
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
    final date = day == null ? saved.day : '${day.day} ${_monthNames[day.month - 1].substring(0, 3)}';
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
