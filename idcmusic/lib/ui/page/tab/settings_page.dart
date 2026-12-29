import 'package:church_of_christ/utils/downloads_flag.dart';

import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/ui/page/feature_tour_page.dart';
import 'package:church_of_christ/ui/page/settings/appearance_settings_page.dart';
import 'package:church_of_christ/ui/page/settings/data_settings_page.dart';
import 'package:church_of_christ/ui/page/settings/home_settings_page.dart';
import 'package:church_of_christ/ui/page/settings/playback_settings_page.dart';
import 'package:church_of_christ/ui/page/settings/rehearsal_settings_page.dart';
import 'package:church_of_christ/ui/page/settings/storage_settings_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/install_tile.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/ui/widgets/support_card.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Portada de Ajustes: «Invítame un café» y una entrada por tema, cada una con
/// su estado actual en el subtítulo. Las opciones viven en `ui/page/settings/`.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final hasSongs = context.select<SongModel, bool>((m) => m.hasSongs);

    return Scaffold(
      backgroundColor: PageBackground.clearColorOf(context),
      bottomNavigationBar: hasSongs && !ShellScope.hostsPlayer(context)
          ? BottomAppBar(child: PlayerWidget(context.read<SongModel>()))
          : null,
      body: PageBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Text('General', style: GetTextStyle.XL(context)),
              ),
              if (AppFeatures.support) ...const [
                SettingsGroupTitle('Apoya Acaplayer'),
                SupportCard(),
              ],
              if (windowClassFor(context) == WindowClass.expanded)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: _topics()),
                  Expanded(child: _about(context)),
                ])
              else ...[
                _topics(),
                _about(context),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _topics() => SettingsGroup(title: 'Ajustes', children: [
        const _Entry('appearance', 'Apariencia', Icons.palette_outlined,
            AppPalette.accent, _appearance, AppearanceSettingsPage()),
        const _Entry('playback', 'Reproducción', Icons.play_circle_outline,
            Color(0xFF42A5F5), _playback, PlaybackSettingsPage()),
        if (AppFeatures.rehearsal)
          const _Entry('rehearsal', 'Modo ensayo', Icons.mic, Color(0xFF00897B),
            _rehearsal, RehearsalSettingsPage()),
        _Entry('home', HomeSettingsPage.title, Icons.wb_twilight_outlined,
            const Color(0xFFE08A3C), _home, const HomeSettingsPage()),
        if (kDownloadsEnabled)
          _Entry('storage', StorageSettingsPage.title,
            Icons.cloud_done_outlined, AppPalette.success, _storage,
            const StorageSettingsPage()),
        _Entry('data', DataSettingsPage.title, Icons.history,
            const Color(0xFF7E57C2), _data, const DataSettingsPage()),
      ]);

  // Sin página intermedia: cada fila ya abre otra pantalla.
  Widget _about(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    return SettingsGroup(title: 'Acerca de', children: [
      if (AppPlatform.isWeb) const InstallTile(),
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
        leading: const LeadIcon(Icons.new_releases_outlined, Color(0xFFEF5350)),
        title: const Text('Novedades de esta versión'),
        trailing: Icon(Icons.chevron_right, color: muted),
        onTap: () => Navigator.of(context).pushNamed('/changelog'),
      ),
    ]);
  }
}

/// Entrada de la portada. Cada una escucha solo lo que muestra su [status],
/// así que un cambio redibuja esa fila y no la lista.
class _Entry extends StatelessWidget {
  final String slug;
  final String title;
  final IconData icon;
  final Color color;
  final String Function(BuildContext context) status;
  final Widget page;
  const _Entry(
      this.slug, this.title, this.icon, this.color, this.status, this.page);

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: ValueKey('settings-$slug'),
      leading: LeadIcon(icon, color),
      title: Text(title),
      subtitle: Text(status(context)),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(SlideLeftRouteBuilder(page)),
    );
  }
}

// Estado de cada tema: solo valores que los modelos ya tienen en memoria.

String _appearance(BuildContext context) {
  final (font, animations) = context
      .select<ThemeModel, (int, bool)>((m) => (m.fontIndex, m.animations));
  final light = context.select<PerformanceModel?, bool>((m) => m?.tier == PerformanceTier.low);
  return [
    Theme.of(context).brightness == Brightness.dark ? 'Oscuro' : 'Claro',
    font == 0 ? 'Letra del sistema' : ThemeModel.fontName(font, context),
    if (!animations) 'Sin animaciones',
    if (light) 'Modo ligero',
  ].join(' · ');
}

String _playback(BuildContext context) {
  final (fade, radio) = context.select<SongModel, (int, bool)>(
      (m) => (m.crossfadeAllowed ? m.crossfadeSeconds : 0, m.radioEnabled));
  return [
    fade == 0 ? 'Sin fundido' : 'Fundido $fade s',
    if (radio) 'Radio',
  ].join(' · ');
}

String _rehearsal(BuildContext context) =>
    AppModeModel.watchMode(context) == AppMode.rehearsal
        ? 'Activado'
        : 'Desactivado';

String _home(BuildContext context) {
  final (enabled, notify, hour, minute) =
      context.select<DailyMessageModel?, (bool, bool, int, int)>((m) => (
            m?.enabled ?? false,
            m?.notify ?? false,
            m?.hour ?? 0,
            m?.minute ?? 0,
          ));
  return [
    enabled ? 'Mensaje del día' : 'Sin mensaje del día',
    if (notify && AppFeatures.dailyNotification)
      'Aviso ${TimeOfDay(hour: hour, minute: minute).format(context)}',
  ].join(' · ');
}

String _storage(BuildContext context) =>
    context.select<DownloadModel, String>(downloadsSummary);

String _data(BuildContext context) {
  final n = context.select<HistoryModel, int>((m) => m.songsPlayedAtLeast(1));
  if (n == 0) return 'Sin historial';
  return '$n ${n == 1 ? 'canción escuchada' : 'canciones escuchadas'}';
}

