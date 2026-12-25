import 'dart:io';

import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/ui/page/saved_messages_page.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/service/playback_controls_service.dart';
import 'package:church_of_christ/ui/widgets/backup_flow.dart';
import 'package:church_of_christ/ui/widgets/playback_controls_tile.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/ui/widgets/sleep_timer_sheet.dart';
import 'package:church_of_christ/ui/widgets/support_card.dart';
import 'package:church_of_christ/ui/widgets/widget_mascot_sheet.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/ui/page/equalizer_page.dart';
import 'package:church_of_christ/ui/page/feature_tour_page.dart';
import 'package:church_of_christ/ui/widgets/crossfade_sheet.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Ajustes agrupados: Apariencia, Apoya Acaplayer, Reproducción, Descargas, Datos y Acerca de.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  /// Modo de la app (escuchándolo); null si no está en el árbol (tests).
  AppModeModel? _appMode(BuildContext context) {
    try {
      return context.watch<AppModeModel>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final songModel = context.watch<SongModel>();
    final theme = context.watch<ThemeModel>();
    final downloads = context.watch<DownloadModel>();
    final locals = context.watch<LocalSongsModel>();
    final history = context.watch<HistoryModel>();
    final muted = AppPalette.mutedOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      bottomNavigationBar: songModel.hasSongs
          ? BottomAppBar(child: PlayerWidget(songModel))
          : null,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text('General', style: GetTextStyle.XL(context)),
            ),
            SettingsGroup(title: 'Apariencia', children: [
              SwitchListTile(
                secondary: LeadIcon(isDark ? Icons.dark_mode : Icons.light_mode,
                    const Color(0xFF6C7BD9)),
                title: const Text('Modo oscuro'),
                subtitle:
                    MediaQuery.platformBrightnessOf(context) == Brightness.dark
                        ? const Text('Sigue el modo oscuro del teléfono')
                        : null,
                value: isDark,
                onChanged:
                    MediaQuery.platformBrightnessOf(context) == Brightness.dark
                        ? null
                        : (v) => theme.switchTheme(useDarkMode: v),
              ),
              SwitchListTile(
                key: const ValueKey('settings-animations'),
                secondary: const LeadIcon(Icons.animation_rounded, Color(0xFF2EA8A0)),
                title: const Text('Animaciones'),
                subtitle: Text(theme.animations
                    ? 'Desactívalas si el teléfono va lento'
                    : 'Sin movimiento: las pantallas cambian al instante'),
                value: theme.animations,
                onChanged: theme.setAnimations,
              ),
              // Plegado: la paleta ocupa media pantalla y se cambia una vez.
              ExpansionTile(
                leading:
                    const LeadIcon(Icons.palette_outlined, AppPalette.accent),
                title: const Text('Color de acento'),
                subtitle: Text(_Swatch.nameOf(theme.themeColor)),
                trailing: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                      color: theme.themeColor, shape: BoxShape.circle),
                ),
                shape: const Border(),
                collapsedShape: const Border(),
                childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                children: [
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final c in ThemeModel.accentChoices)
                      _Swatch(
                        color: c,
                        selected: theme.themeColor == c,
                        onTap: () => theme.switchTheme(color: c),
                      ),
                  ]),
                ],
              ),
              const ListTile(
                leading: LeadIcon(Icons.text_fields, Color(0xFF26A69A)),
                title: Text('Tipografía'),
              ),
              // Debajo del título y a todo el ancho: como trailing, con la
              // fuente del sistema agrandada aplastaba el título en vertical.
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [
                      for (var i = 0; i < ThemeModel.fontValueList.length; i++)
                        ButtonSegment(
                            value: i,
                            label: Text(ThemeModel.fontName(i, context))),
                    ],
                    selected: {theme.fontIndex},
                    onSelectionChanged: (s) => theme.switchFont(s.first),
                  ),
                ),
              ),
            ]),
            const _DailyMessageSettings(),
            if (!Platform.isIOS) const _HomeWidgetSettings(),
            if (!Platform.isIOS) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 6),
                child: Text('APOYA ACAPLAYER',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: muted)),
              ),
              const SupportCard(),
            ],
            SettingsGroup(title: 'Reproducción', children: [
              ValueListenableBuilder<Duration?>(
                valueListenable: songModel.sleepRemaining,
                builder: (context, left, _) => ListTile(
                  leading:
                      const LeadIcon(Icons.bedtime_outlined, Color(0xFF9C6ADE)),
                  title: const Text('Temporizador de apagado'),
                  subtitle: Text(left == null
                      ? 'Pausar la música después de un rato'
                      : 'Se pausa en ${_fmt(left)}'),
                  trailing: left == null
                      ? const Icon(Icons.chevron_right)
                      : TextButton(
                          onPressed: songModel.cancelSleepTimer,
                          child: const Text('Cancelar')),
                  onTap: () => SleepTimerSheet.show(context),
                ),
              ),
              SwitchListTile(
                secondary: const LeadIcon(
                    Icons.headphones_outlined, Color(0xFFE2B93B)),
                title: const Text('Pausar al quitar los auriculares'),
                subtitle: const Text(
                    'Las llamadas siempre pausan la música y se retoma al colgar'),
                value: songModel.pauseOnUnplug,
                onChanged: songModel.setPauseOnUnplug,
              ),
              ListTile(
                leading: const LeadIcon(Icons.blur_linear, Color(0xFF4FA3A5)),
                title: const Text('Fundido entre canciones'),
                subtitle: Text(songModel.crossfadeSeconds == 0
                    ? 'Apagado · las canciones ya se encadenan sin silencios'
                    : '${crossfadeLabel(songModel.crossfadeSeconds)} · suaviza el cambio de canción'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => CrossfadeSheet.show(context),
              ),
              if (songModel.equalizer != null)
                ListTile(
                  leading: const LeadIcon(Icons.equalizer, Color(0xFFD9822B)),
                  title: const Text('Ecualizador'),
                  subtitle: ListenableBuilder(
                    listenable: songModel.equalizer!,
                    builder: (context, _) {
                      final eq = songModel.equalizer!;
                      return Text(!eq.enabled ? 'Desactivado' : (eq.preset?.label ?? 'Personalizado'));
                    },
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => EqualizerPage.open(context),
                ),
              if (Platform.isAndroid)
                PlaybackControlsTile(service: context.read<PlaybackControlsService>()),
              SwitchListTile(
                secondary: const LeadIcon(Icons.radio_outlined, Color(0xFF26A69A)),
                title: const Text('Seguir con canciones parecidas al terminar la cola'),
                subtitle: const Text('Radio: mismo artista, álbum o tema'),
                value: songModel.radioEnabled,
                onChanged: songModel.setRadioEnabled,
              ),
              if (_appMode(context) case final AppModeModel appMode)
                SwitchListTile(
                  secondary: const LeadIcon(Icons.mic, Color(0xFF00897B)),
                  title: const Text('Modo ensayo'),
                  subtitle: const Text('El inicio pasa a ser el repertorio coral con mezcla de voces'),
                  value: appMode.rehearsal,
                  onChanged: (v) => appMode.setMode(v ? AppMode.rehearsal : AppMode.classic),
                ),
              SwitchListTile(
                secondary: const LeadIcon(Icons.record_voice_over_outlined, Color(0xFFF26B1D)),
                title: const Text('Agrupar pistas Vox Estudio por canto'),
                subtitle: const Text('«Práctica coral» muestra un canto con todas sus voces'),
                value: ChoralPrefs.groupByCanto,
                onChanged: (v) async {
                  await ChoralPrefs.setGroupByCanto(v);
                  if (mounted) setState(() {});
                },
              ),
              ListTile(
                leading: const LeadIcon(Icons.insights_outlined, Color(0xFF7E57C2)),
                title: const Text('Estadísticas de escucha'),
                subtitle: const Text('Minutos, racha y lo más escuchado'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => StatsPage.open(context),
              ),
              ListTile(
                enabled: !history.isEmpty,
                leading: const LeadIcon(Icons.history, Color(0xFF5C6BC0)),
                title: const Text('Borrar historial de escucha'),
                subtitle: Text(history.isEmpty
                    ? 'Aún no hay nada guardado'
                    : 'Recientes y más escuchadas; solo en este teléfono'),
                onTap: history.isEmpty
                    ? null
                    : () => _clearHistory(context, history),
              ),
            ]),
            if (!Platform.isIOS)
              SettingsGroup(title: 'Descargas', children: [
                ListTile(
                  leading: const LeadIcon(
                      Icons.cloud_done_outlined, AppPalette.success),
                  title: const Text('Canciones descargadas'),
                  subtitle: Text(_downloadsSummary(downloads)),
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
            SettingsGroup(title: 'Datos', children: [
              ListTile(
                leading: const LeadIcon(Icons.upload_file_outlined, Color(0xFF5C6BC0)),
                title: const Text('Exportar respaldo'),
                subtitle: const Text(
                    'Guarda tus favoritas y listas en un archivo para llevarlas a otro teléfono'),
                trailing: Icon(Icons.chevron_right, color: muted),
                onTap: () => BackupFlow.exportBackup(context),
              ),
              ListTile(
                leading: const LeadIcon(Icons.download_outlined, Color(0xFF66BB6A)),
                title: const Text('Importar respaldo'),
                subtitle: const Text(
                    'Recupera favoritas y listas desde un archivo de respaldo'),
                trailing: Icon(Icons.chevron_right, color: muted),
                onTap: () => BackupFlow.importBackup(context),
              ),
            ]),
            SettingsGroup(title: 'Acerca de', children: [
              ListTile(
                leading: const LeadIcon(Icons.info_outline, Color(0xFF42A5F5)),
                title: const Text('Información de la app'),
                trailing: Icon(Icons.chevron_right, color: muted),
                onTap: () => Navigator.of(context).pushNamed('/about'),
              ),
              ListTile(
                leading: const LeadIcon(Icons.explore_outlined, Color(0xFFFFA726)),
                title: const Text('Guía de novedades'),
                subtitle: const Text('Qué hay de nuevo y cómo llegar a cada función'),
                trailing: Icon(Icons.chevron_right, color: muted),
                onTap: () => FeatureTourPage.open(context),
              ),
              ListTile(
                leading: const LeadIcon(
                    Icons.new_releases_outlined, Color(0xFFEF5350)),
                title: const Text('Novedades de esta versión'),
                trailing: Icon(Icons.chevron_right, color: muted),
                onTap: () => Navigator.of(context).pushNamed('/changelog'),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
              child: Text('Hecho con ♥ por Ed Acu 👽',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: muted)),
            ),
          ],
        ),
      ),
    );
  }

  String _downloadsSummary(DownloadModel dm) {
    final songs = dm.downloadSong;
    if (songs.isEmpty) return 'Ninguna todavía';
    final bytes = dm.totalBytes; // precalculado fuera del build, sin I/O aquí
    return '${songs.length} ${songs.length == 1 ? 'canción' : 'canciones'} · ${(bytes / (1024 * 1024)).toStringAsFixed(0)} MB';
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

  Future<void> _clearHistory(BuildContext context, HistoryModel history) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Borrar historial de escucha'),
        content: const Text(
            'Se olvidará lo que escuchaste y cuántas veces: desaparecen '
            '"Recientes" y "Tus más escuchadas" de Inicio. '
            'Tus canciones, favoritas y listas no se tocan.'),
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
    await history.clear();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Historial de escucha borrado')));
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
}

class _Swatch extends StatelessWidget {
  final MaterialColor color;
  final bool selected;
  final VoidCallback onTap;
  const _Swatch(
      {required this.color, required this.selected, required this.onTap});

  static const _names = <int, String>{
    0xFFF26B1D: 'Naranja Acaplayer',
    0xFFF44336: 'Rojo',
    0xFFE91E63: 'Rosa',
    0xFF9C27B0: 'Morado',
    0xFF673AB7: 'Violeta',
    0xFF3F51B5: 'Índigo',
    0xFF2196F3: 'Azul',
    0xFF03A9F4: 'Azul claro',
    0xFF00BCD4: 'Cian',
    0xFF009688: 'Verde azulado',
    0xFF4CAF50: 'Verde',
    0xFF8BC34A: 'Verde claro',
    0xFFCDDC39: 'Lima',
    0xFFFFEB3B: 'Amarillo',
    0xFFFFC107: 'Ámbar',
    0xFFFF9800: 'Naranja',
    0xFFFF5722: 'Naranja oscuro',
    0xFF795548: 'Marrón',
    0xFF607D8B: 'Gris azulado',
  };

  /// Nombre legible del color, para el subtítulo del ajuste y el lector de
  /// pantalla.
  static String nameOf(MaterialColor color) => _names[color.toARGB32()] ?? 'Color';

  @override
  Widget build(BuildContext context) {
    final name = nameOf(color);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      child: InkWell(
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
          child: selected
              ? const Icon(Icons.check, size: 18, color: Colors.white)
              : null,
        ),
      ),
    );
  }
}

String _fmt(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Ajustes › Inicio: mensaje del día, guardados y notificación diaria.
class _DailyMessageSettings extends StatelessWidget {
  const _DailyMessageSettings();

  static String _time(BuildContext context, int h, int m) =>
      TimeOfDay(hour: h, minute: m).format(context);

  @override
  Widget build(BuildContext context) {
    final daily = context.watch<DailyMessageModel?>();
    if (daily == null) return const SizedBox.shrink();
    return SettingsGroup(title: 'Inicio', children: [
      SwitchListTile(
        secondary: const LeadIcon(Icons.wb_twilight_outlined, Color(0xFFE08A3C)),
        title: const Text('Mensaje del día en Inicio'),
        subtitle: const Text('Un versículo o una frase, con una canción sugerida'),
        value: daily.enabled,
        onChanged: daily.setEnabled,
      ),
      ListTile(
        leading: const LeadIcon(Icons.bookmark_border, Color(0xFF6A8DDE)),
        title: const Text('Mensajes guardados'),
        subtitle: Text(daily.saved.isEmpty
            ? 'Aún no hay ninguno'
            : '${daily.saved.length} ${daily.saved.length == 1 ? 'mensaje' : 'mensajes'}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => SavedMessagesPage.open(context),
      ),
      SwitchListTile(
        secondary: const LeadIcon(Icons.notifications_none, Color(0xFF3C9A6B)),
        title: const Text('Notificación diaria'),
        subtitle: const Text('El mensaje del día y su canción'),
        value: daily.notify,
        onChanged: daily.setNotify,
      ),
      if (daily.notify)
        ListTile(
          leading: const LeadIcon(Icons.schedule, Color(0xFF9C6ADE)),
          title: const Text('Hora del aviso'),
          trailing: Text(_time(context, daily.hour, daily.minute),
              style: const TextStyle(fontWeight: FontWeight.w700)),
          onTap: () async {
            final picked = await showTimePicker(
              context: context,
              initialTime: TimeOfDay(hour: daily.hour, minute: daily.minute),
              helpText: 'Hora del mensaje del día',
            );
            if (picked != null) await daily.setTime(picked.hour, picked.minute);
          },
        ),
    ]);
  }
}

/// Ajustes › Widget de inicio: mascota animada y anclar el widget (Android 8+).
class _HomeWidgetSettings extends StatelessWidget {
  const _HomeWidgetSettings();

  @override
  Widget build(BuildContext context) {
    final widgets = context.watch<WidgetSettingsModel?>();
    if (widgets == null) return const SizedBox.shrink();
    return SettingsGroup(title: 'Widget de inicio', children: [
      ListTile(
        leading: const LeadIcon(Icons.headphones_outlined, Color(0xFFF26B1D)),
        title: const Text('Mascota'),
        subtitle: Text(widgets.mascot.label),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => WidgetMascotSheet.show(context),
      ),
      // La consulta queda memorizada en el modelo: se hace una vez por sesión.
      FutureBuilder<bool>(
        future: widgets.canPin(),
        builder: (context, snap) {
          if (snap.data != true) return const SizedBox.shrink();
          return ListTile(
            leading: const LeadIcon(Icons.add_to_home_screen, Color(0xFF5FB236)),
            title: const Text('Agregar a la pantalla de inicio'),
            subtitle: const Text('Android te pedirá dónde ponerlo'),
            onTap: widgets.requestPin,
          );
        },
      ),
    ]);
  }
}
