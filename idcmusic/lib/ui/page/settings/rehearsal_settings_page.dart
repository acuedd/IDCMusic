import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/ui/page/settings/settings_scaffold.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Ajustes › Modo ensayo: el inicio coral y cómo se agrupan las pistas de voces.
class RehearsalSettingsPage extends StatefulWidget {
  const RehearsalSettingsPage({super.key});

  @override
  State<RehearsalSettingsPage> createState() => _RehearsalSettingsPageState();
}

class _RehearsalSettingsPageState extends State<RehearsalSettingsPage> {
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
    return SettingsScaffold(title: 'Modo ensayo', children: [
      SettingsGroup(children: [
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
      ]),
    ]);
  }
}
