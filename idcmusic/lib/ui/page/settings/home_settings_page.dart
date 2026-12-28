import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/ui/page/saved_messages_page.dart';
import 'package:church_of_christ/ui/page/settings/settings_scaffold.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/ui/widgets/widget_mascot_sheet.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Ajustes › Inicio y widget: mensaje del día, su aviso y el widget de la pantalla de inicio.
class HomeSettingsPage extends StatelessWidget {
  const HomeSettingsPage({super.key});

  static String get title => AppPlatform.isWeb ? 'Inicio' : 'Inicio y widget';

  @override
  Widget build(BuildContext context) {
    return SettingsScaffold(title: title, children: [
      const _DailyMessageSettings(),
      if (!AppPlatform.isWeb && !AppPlatform.isIOS) const _HomeWidgetSettings(),
    ]);
  }
}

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
        title: const Text('Mis devocionales'),
        subtitle: Text(daily.saved.isEmpty
            ? 'Aún no hay ninguno'
            : '${daily.saved.length} ${daily.saved.length == 1 ? 'mensaje' : 'mensajes'}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => SavedMessagesPage.open(context),
      ),
      if (AppFeatures.dailyNotification)
        SwitchListTile(
        secondary: const LeadIcon(Icons.notifications_none, Color(0xFF3C9A6B)),
        title: const Text('Notificación diaria'),
        subtitle: const Text('El mensaje del día y su canción'),
        value: daily.notify,
        onChanged: daily.setNotify,
      ),
      if (daily.notify && AppFeatures.dailyNotification)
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
