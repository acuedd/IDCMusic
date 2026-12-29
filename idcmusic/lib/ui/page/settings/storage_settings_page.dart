import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/service/offline_bridge.dart';
import 'package:church_of_christ/ui/page/settings/settings_scaffold.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Ajustes › Descargas y archivos: lo que ocupa la app y la restricción de
/// wifi. En web es «Almacenamiento»: las descargas y el espacio del navegador.
class StorageSettingsPage extends StatelessWidget {
  const StorageSettingsPage({super.key});

  static String get title => AppPlatform.isWeb ? 'Almacenamiento' : 'Descargas y archivos';

  @override
  Widget build(BuildContext context) {
    if (AppPlatform.isWeb) return const _BrowserStorage();
    final downloads = context.watch<DownloadModel>();
    final locals = context.watch<LocalSongsModel>();
    return SettingsScaffold(title: title, children: [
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

class _BrowserStorage extends StatefulWidget {
  const _BrowserStorage();

  @override
  State<_BrowserStorage> createState() => _BrowserStorageState();
}

class _BrowserStorageState extends State<_BrowserStorage> {
  late Future<StorageEstimate> _estimate;

  @override
  void initState() {
    super.initState();
    _estimate = OfflineBridge.instance.estimate();
  }

  Future<void> _clear(DownloadModel downloads) async {
    await _clearDownloads(context, downloads);
    if (!mounted) return;
    setState(() {
      _estimate = OfflineBridge.instance.estimate();
    });
  }

  static String _space(AsyncSnapshot<StorageEstimate> snapshot) {
    if (snapshot.hasError) return 'El navegador no lo informa';
    final e = snapshot.data;
    if (e == null) return 'Calculando…';
    return e.quota > 0 ? '${formatSpace(e.usage)} de ${formatSpace(e.quota)}' : 'El navegador no lo informa';
  }

  @override
  Widget build(BuildContext context) {
    final downloads = context.watch<DownloadModel>();
    return SettingsScaffold(title: StorageSettingsPage.title, children: [
      FutureBuilder<StorageEstimate>(
        future: _estimate,
        builder: (context, snapshot) => SettingsGroup(children: [
          ListTile(
            leading: const LeadIcon(Icons.cloud_done_outlined, AppPalette.success),
            title: const Text('Descargas'),
            subtitle: Text(downloadsSummary(downloads)),
            trailing: downloads.downloadSong.isEmpty
                ? null
                : TextButton(onPressed: () => _clear(downloads), child: const Text('Borrar todas')),
          ),
          ListTile(
            leading: const LeadIcon(Icons.sd_storage_outlined, Color(0xFF8D6E63)),
            title: const Text('Espacio del navegador'),
            subtitle: Text(_space(snapshot)),
          ),
          if (snapshot.data case final e?)
            e.persisted
                ? const ListTile(
                    leading: LeadIcon(Icons.verified_user_outlined, AppPalette.success),
                    title: Text('Protegido'),
                    subtitle: Text('El navegador conserva las descargas'),
                  )
                : const ListTile(
                    leading: LeadIcon(Icons.info_outline, Color(0xFFFFA726)),
                    title: Text('Sin proteger'),
                    subtitle: Text('El navegador puede borrar las descargas si falta espacio'),
                  ),
        ]),
      ),
    ]);
  }
}

/// «120 MB» por debajo de 1 GB; desde ahí, «2 GB» o «1,5 GB».
@visibleForTesting
String formatSpace(int bytes) {
  const mb = 1024 * 1024;
  if (bytes < 1024 * mb) return '${(bytes / mb).toStringAsFixed(0)} MB';
  final gb = (bytes / (1024 * mb)).toStringAsFixed(1);
  return '${gb.endsWith('.0') ? gb.substring(0, gb.length - 2) : gb.replaceFirst('.', ',')} GB';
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
