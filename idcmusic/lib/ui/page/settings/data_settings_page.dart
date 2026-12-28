import 'package:church_of_christ/model/history_model.dart';
import 'package:church_of_christ/ui/page/settings/settings_scaffold.dart';
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:church_of_christ/ui/widgets/backup_flow.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Ajustes › Historial y respaldo: estadísticas, borrar historial y copias de favoritas y listas.
class DataSettingsPage extends StatelessWidget {
  const DataSettingsPage({super.key});

  static String get title => AppFeatures.backup ? 'Historial y respaldo' : 'Historial';

  @override
  Widget build(BuildContext context) {
    final history = context.watch<HistoryModel>();
    final muted = AppPalette.mutedOf(context);
    return SettingsScaffold(title: title, children: [
      SettingsGroup(title: 'Historial', children: [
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
      if (AppFeatures.backup)
        SettingsGroup(title: 'Respaldo', children: [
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
    ]);
  }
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
