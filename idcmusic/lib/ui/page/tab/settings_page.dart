import 'dart:io';

import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Ajustes agrupados: Apariencia, Reproducción, Descargas y Acerca de.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final songModel = context.watch<SongModel>();
    final theme = context.watch<ThemeModel>();
    final downloads = context.watch<DownloadModel>();
    final muted = AppPalette.mutedOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      bottomNavigationBar: songModel.hasSongs ? BottomAppBar(child: PlayerWidget(songModel)) : null,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text('General', style: GetTextStyle.XL(context)),
            ),
            _Group(title: 'Apariencia', children: [
              SwitchListTile(
                secondary: Icon(isDark ? Icons.dark_mode : Icons.light_mode, color: muted),
                title: const Text('Modo oscuro'),
                subtitle: MediaQuery.platformBrightnessOf(context) == Brightness.dark
                    ? const Text('Sigue el modo oscuro del teléfono')
                    : null,
                value: isDark,
                onChanged: MediaQuery.platformBrightnessOf(context) == Brightness.dark
                    ? null
                    : (v) => theme.switchTheme(useDarkMode: v),
              ),
              ListTile(
                leading: Icon(Icons.palette_outlined, color: muted),
                title: const Text('Color de acento'),
                subtitle: const Text('El azul de Acaplayer es el predeterminado'),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final c in Colors.primaries)
                    _Swatch(
                      color: c,
                      selected: theme.themeColor == c,
                      onTap: () => theme.switchTheme(color: c),
                    ),
                ]),
              ),
              ListTile(
                leading: Icon(Icons.text_fields, color: muted),
                title: const Text('Tipografía'),
                trailing: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    for (var i = 0; i < ThemeModel.fontValueList.length; i++)
                      ButtonSegment(value: i, label: Text(ThemeModel.fontName(i, context))),
                  ],
                  selected: {theme.fontIndex},
                  onSelectionChanged: (s) => theme.switchFont(s.first),
                ),
              ),
            ]),
            _Group(title: 'Reproducción', children: [
              ValueListenableBuilder<Duration?>(
                valueListenable: songModel.sleepRemaining,
                builder: (context, left, _) => ListTile(
                  leading: Icon(Icons.bedtime_outlined, color: muted),
                  title: const Text('Temporizador de apagado'),
                  subtitle: Text(left == null
                      ? 'Se activa desde el menú del reproductor'
                      : 'Se pausa en ${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}'),
                  trailing: left == null
                      ? null
                      : TextButton(onPressed: songModel.cancelSleepTimer, child: const Text('Cancelar')),
                ),
              ),
              ListTile(
                leading: Icon(Icons.headphones_outlined, color: muted),
                title: const Text('Auriculares y llamadas'),
                subtitle: const Text('Se pausa al desconectar los auriculares y cede el audio en llamadas'),
              ),
            ]),
            if (!Platform.isIOS)
              _Group(title: 'Descargas', children: [
                ListTile(
                  leading: Icon(Icons.cloud_done_outlined, color: muted),
                  title: const Text('Canciones descargadas'),
                  subtitle: Text(_downloadsSummary(downloads)),
                  trailing: downloads.downloadSong.isEmpty
                      ? null
                      : TextButton(
                          onPressed: () => _clearDownloads(context, downloads),
                          child: const Text('Borrar todas'),
                        ),
                ),
              ]),
            _Group(title: 'Acerca de', children: [
              ListTile(
                leading: Icon(Icons.info_outline, color: muted),
                title: const Text('Información de la app'),
                trailing: Icon(Icons.chevron_right, color: muted),
                onTap: () => Navigator.of(context).pushNamed('/about'),
              ),
              ListTile(
                leading: Icon(Icons.new_releases_outlined, color: muted),
                title: const Text('Novedades de esta versión'),
                trailing: Icon(Icons.chevron_right, color: muted),
                onTap: () => Navigator.of(context).pushNamed('/changelog'),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: Text('Hecho con ♥ por Ed Acu 👽',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: muted)),
            ),
          ],
        ),
      ),
    );
  }

  String _downloadsSummary(DownloadModel dm) {
    final songs = dm.downloadSong;
    if (songs.isEmpty) return 'Ninguna todavía';
    var bytes = 0;
    for (final s in songs) {
      final p = dm.localPathFor(s);
      if (p != null) {
        try {
          bytes += File(p).lengthSync();
        } catch (_) {}
      }
    }
    return '${songs.length} ${songs.length == 1 ? 'canción' : 'canciones'} · ${(bytes / (1024 * 1024)).toStringAsFixed(0)} MB';
  }

  Future<void> _clearDownloads(BuildContext context, DownloadModel dm) async {
    final n = dm.downloadSong.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Borrar todas las descargas'),
        content: Text('Se eliminarán $n ${n == 1 ? 'canción descargada' : 'canciones descargadas'}. '
            'Seguirán disponibles en línea.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true) return;
    await dm.removeMany(List.of(dm.downloadSong));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Descargas eliminadas')));
  }
}

class _Group extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Group({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
        child: Text(title.toUpperCase(),
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1, color: AppPalette.mutedOf(context))),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Material(
          color: AppPalette.surface2Of(context),
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ),
    ]);
  }
}

class _Swatch extends StatelessWidget {
  final MaterialColor color;
  final bool selected;
  final VoidCallback onTap;
  const _Swatch({required this.color, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: selected ? Border.all(color: Colors.white, width: 3) : null,
        ),
        child: selected ? const Icon(Icons.check, size: 18, color: Colors.white) : null,
      ),
    );
  }
}
