import 'package:church_of_christ/ui/page/feature_tour_page.dart';
import 'package:church_of_christ/ui/page/settings/settings_scaffold.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Ajustes › Acerca de: información de la app y novedades.
class AboutSettingsPage extends StatelessWidget {
  const AboutSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    return SettingsScaffold(title: 'Acerca de', children: [
      SettingsGroup(children: [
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
    ]);
  }
}
