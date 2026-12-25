import 'dart:async';

import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/repertoires_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/ui/page/rehearsal/repertoire_page.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Importa un repertorio compartido por enlace y ofrece descargar todas sus
/// voces. Misma secuencia que la importación de listas en `Tabnavigator`:
/// catálogo listo, espera del refresco si faltan pistas, diálogo.
Future<void> importRepertoire(
  BuildContext context,
  RepertoireLink link, {
  required Future<HomeModel> Function() readyCatalog,
  required Future<void> Function(HomeModel home) waitForRefresh,
  required void Function(String msg, {SnackBarAction? action}) toast,
}) async {
  final home = await readyCatalog();
  if (!context.mounted) return;
  var songs = DeepLinks.repertoireFor(home.catalog, link);
  int tracks() => songs.fold(0, (n, c) => n + c.tracks.length);
  if (tracks() < link.songIds.length && home.fromCache) {
    await waitForRefresh(home);
    if (!context.mounted) return;
    songs = DeepLinks.repertoireFor(home.catalog, link);
  }
  if (songs.isEmpty) {
    toast('No se encontró ningún canto de este repertorio');
    return;
  }
  final n = songs.length;
  final ok = await _ask(
    context,
    title: 'Importar repertorio «${link.name}» ($n ${n == 1 ? 'canto' : 'cantos'})',
    content: link.voice == null ? null : 'Voz sugerida: ${link.voice}',
    no: 'Cancelar',
    yes: 'Importar',
  );
  if (ok != true || !context.mounted) return;
  final model = context.read<RepertoiresModel>();
  final downloads = context.read<DownloadModel>();
  if (!model.isLoaded) await model.load();
  final result = await model.importShared(link.name, [for (final c in songs) c.key], voice: link.voice);
  if (result == null || !context.mounted) return;
  final id = result.repertoire.id;

  final pending = [for (final c in songs) ...c.songs.where((s) => !downloads.isDownload(s))];
  if (pending.isNotEmpty) {
    final m = pending.length;
    final now = await _ask(
      context,
      title: 'Descargar todas las voces ($m ${m == 1 ? 'pista' : 'pistas'})',
      content: 'Así puedes ensayar sin conexión.',
      no: 'Después',
      yes: 'Ahora',
    );
    if (now == true) unawaited(downloads.downloadMany(pending));
    if (!context.mounted) return;
  }
  toast('Repertorio «${result.repertoire.name}» ${result.created ? 'importado' : 'ya estaba guardado'}',
      action: SnackBarAction(
        label: 'Abrir',
        onPressed: () {
          if (context.mounted) RepertoirePage.open(context, id);
        },
      ));
}

Future<bool?> _ask(BuildContext context,
        {required String title, String? content, required String no, required String yes}) =>
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: content == null ? null : Text(content),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(no)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
        ],
      ),
    );
