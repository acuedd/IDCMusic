import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// «Mensajes guardados»: los mensajes del día marcados con el marcador.
class SavedMessagesPage extends StatelessWidget {
  const SavedMessagesPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const SavedMessagesPage()));

  static const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

  static String _label(String day) {
    final d = parseDayKey(day);
    return d == null ? day : '${d.day} ${_months[d.month - 1]} ${d.year}';
  }

  Song? _songOf(BuildContext context, SavedMessage s) {
    if (s.songId == null) return null;
    final songs = context.read<HomeModel?>()?.catalog.songs ?? const <Song>[];
    for (final song in songs) {
      if ('${song.songid}' == s.songId) return song;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<DailyMessageModel>();
    final items = model.saved;
    final muted = AppPalette.mutedOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Mensajes guardados')),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text('Aún no guardas mensajes. Toca el marcador en «Mensaje de hoy» para guardarlo aquí.',
                    textAlign: TextAlign.center, style: TextStyle(color: muted)),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 20, endIndent: 20),
              itemBuilder: (context, i) {
                final s = items[i];
                return Dismissible(
                  key: ValueKey('saved-${s.key}'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 24),
                    color: Colors.redAccent.withAlpha(140),
                    child: const Icon(Icons.bookmark_remove_outlined, color: Colors.white),
                  ),
                  onDismissed: (_) {
                    Haptics.medium();
                    model.remove(s);
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(SnackBar(
                        content: const Text('Mensaje quitado de guardados'),
                        action: SnackBarAction(label: 'Deshacer', onPressed: () => model.restore(s)),
                      ));
                  },
                  child: ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
                    title: Text(s.text, style: const TextStyle(fontSize: 15, height: 1.3)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('${s.source} · ${_label(s.day)}', style: TextStyle(fontSize: 12, color: muted)),
                    ),
                    trailing: IconButton(
                      tooltip: 'Compartir',
                      icon: const Icon(Icons.share_outlined),
                      onPressed: () => Utils.shareText(shareTextFor(s.asMessage, _songOf(context, s))),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
