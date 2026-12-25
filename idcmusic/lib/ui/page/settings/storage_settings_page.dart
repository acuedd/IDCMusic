import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/ui/page/settings/settings_scaffold.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Ajustes › Descargas y archivos: lo que ocupa la app y la restricción de wifi.
class StorageSettingsPage extends StatelessWidget {
  const StorageSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final downloads = context.watch<DownloadModel>();
    final locals = context.watch<LocalSongsModel>();
    return SettingsScaffold(title: 'Descargas y archivos', children: [
      SettingsGroup(children: [
        ListTile(
          leading: const LeadIcon(
              Icons.cloud_done_outlined, AppPalette.success),
          title: const Text('Canciones descargadas'),
          subtitle: Text(downloadsSummary(downloads)),
          trailing: downloads.downloadSong.isEmpty
              ? null
              : TextButton(
                  onPressed: () => _clearDownloads(context, downloads),
                  child: const Text('Borrar todas'),
                ),
        ),
        ListTile(
          leading: const LeadIcon(
              Icons.sd_storage_outlined, Color(0xFF8D6E63)),
          title: const Text('Archivos locales'),
          subtitle: Text(_localsSummary(locals)),
          trailing: locals.songs.isEmpty
              ? null
              : TextButton(
                  onPressed: () => _clearLocals(context, locals),
                  child: const Text('Borrar todos'),
                ),
        ),
        SwitchListTile(
          secondary: const LeadIcon(Icons.wifi, Color(0xFF26A69A)),
          title: const Text('Solo con wifi'),
          subtitle:
              const Text('Evita gastar datos móviles al descargar'),
          value: downloads.wifiOnly,
          onChanged: (v) => downloads.wifiOnly = v,
        ),
      ]),
    ]);
  }
}

/// «12 canciones · 48 MB». Usa el total precalculado del modelo, sin leer el
/// disco; lo comparte la portada de Ajustes.
String downloadsSummary(DownloadModel dm) {
  final n = dm.downloadSong.length;
  if (n == 0) return 'Ninguna todavía';
  return '$n ${n == 1 ? 'canción' : 'canciones'} · ${(dm.totalBytes / (1024 * 1024)).toStringAsFixed(0)} MB';
}

String _localsSummary(LocalSongsModel lm) {
  final n = lm.songs.length;
  if (n == 0) return 'Ninguno todavía';
  return '$n ${n == 1 ? 'canción' : 'canciones'} · ${(lm.totalBytes / (1024 * 1024)).toStringAsFixed(0)} MB';
}

Future<void> _clearLocals(BuildContext context, LocalSongsModel lm) async {
  final n = lm.songs.length;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Borrar archivos locales'),
      content: Text(
          'Se quitarán $n ${n == 1 ? 'canción importada' : 'canciones importadas'} de la app. '
          'Los archivos originales de tu teléfono no se tocan.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Borrar')),
      ],
    ),
  );
  if (ok != true) return;
  await lm.removeMany(List.of(lm.songs));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Archivos locales eliminados')));
}

Future<void> _clearDownloads(BuildContext context, DownloadModel dm) async {
  final n = dm.downloadSong.length;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Borrar todas las descargas'),
      content: Text(
          'Se eliminarán $n ${n == 1 ? 'canción descargada' : 'canciones descargadas'}. '
          'Seguirán disponibles en línea.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Borrar')),
      ],
    ),
  );
  if (ok != true) return;
  await dm.removeMany(List.of(dm.downloadSong));
  await dm.clearLyrics();
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(const SnackBar(content: Text('Descargas eliminadas')));
}
