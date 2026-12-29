import 'package:church_of_christ/service/playback_controls_service.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Fila de Ajustes que vigila si Android y One UI pueden mostrar los controles
/// de reproducción. Si la app o su categoría están bloqueadas avisa y lleva al
/// ajuste exacto; si no, ofrece la guía para el panel rápido, la pantalla de
/// bloqueo y la Now Bar de Samsung. Se refresca al volver de los ajustes.
class PlaybackControlsTile extends StatefulWidget {
  final PlaybackControlsService service;
  const PlaybackControlsTile({super.key, required this.service});

  @override
  State<PlaybackControlsTile> createState() => _PlaybackControlsTileState();
}

class _PlaybackControlsTileState extends State<PlaybackControlsTile> with WidgetsBindingObserver {
  PlaybackControlsStatus? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final s = await widget.service.status();
    if (mounted) setState(() => _status = s);
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final muted = AppPalette.mutedOf(context);
    if (status == null) {
      return const ListTile(
        leading: LeadIcon(Icons.play_circle_outline, Color(0xFF42A5F5)),
        title: Text('Controles de reproducción'),
        subtitle: Text('Comprobando…'),
      );
    }
    if (status.controlsHidden) {
      final danger = Theme.of(context).colorScheme.error;
      return ListTile(
        leading: LeadIcon(Icons.notifications_off_outlined, danger),
        title: const Text('Controles de reproducción ocultos'),
        subtitle: Text(status.channelBlocked
            ? 'La categoría «Reproducción» está desactivada; sin ella no hay controles en la pantalla de bloqueo ni en el panel'
            : 'Las notificaciones de Acaplayer están desactivadas; sin ellas no hay controles en la pantalla de bloqueo ni en el panel'),
        isThreeLine: true,
        trailing: FilledButton(
          onPressed: () => status.channelBlocked
              ? widget.service.openChannelSettings()
              : widget.service.openNotificationSettings(),
          child: const Text('Activar'),
        ),
      );
    }
    return ListTile(
      leading: const LeadIcon(Icons.play_circle_outline, Color(0xFF42A5F5)),
      title: const Text('Controles de reproducción'),
      subtitle: Text(status.isSamsung
          ? 'Activados. ¿No salen en el panel o la Now Bar? Toca para revisar'
          : 'Activados. ¿No los ves al minimizar? Toca para revisar'),
      trailing: Icon(Icons.chevron_right, color: muted),
      onTap: () => PlaybackControlsHelpSheet.show(context, widget.service, status),
    );
  }
}

/// Pasos para que los controles aparezcan, con accesos directos a los ajustes
/// del sistema. Los pasos de la Now Bar solo se muestran en Samsung.
class PlaybackControlsHelpSheet extends StatelessWidget {
  final PlaybackControlsService service;
  final PlaybackControlsStatus status;
  const PlaybackControlsHelpSheet({super.key, required this.service, required this.status});

  static Future<void> show(BuildContext context, PlaybackControlsService service, PlaybackControlsStatus status) {
    return showGlassSheet<void>(
      context,
      builder: (_) => PlaybackControlsHelpSheet(service: service, status: status),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    final steps = <(IconData, String, String)>[
      if (status.isSamsung) ...[
        (
          Icons.view_agenda_outlined,
          'Now Bar',
          'Ajustes del teléfono › Pantalla de bloqueo y AOD › Now Bar: activa «Reproducción de medios». La Now Bar muestra la última app que reprodujo música; si Spotify o YouTube Music sonaron después, vuelve a dar play en Acaplayer.',
        ),
        (
          Icons.swipe_down_outlined,
          'Panel rápido',
          'Desliza desde arriba dos veces: los controles salen en la sección de medios del panel, no en la lista de notificaciones. En Ajustes › Notificaciones › Ajustes avanzados debe estar activo «Mostrar medios y dispositivos».',
        ),
      ] else
        (
          Icons.swipe_down_outlined,
          'Panel rápido y pantalla de bloqueo',
          'Con música sonando, desliza desde arriba: los controles salen en la sección de medios del panel y en la pantalla de bloqueo.',
        ),
      (
        Icons.notifications_active_outlined,
        'Notificaciones de Acaplayer',
        'Además del interruptor general, la categoría «Reproducción» debe estar activa y en modo detallado, no silenciosa ni minimizada.',
      ),
      if (!status.batteryUnrestricted)
        (
          Icons.battery_saver_outlined,
          'Batería',
          'Si la música se corta al minimizar, pon Acaplayer en «Sin restricciones» y sácala de las apps en suspensión profunda.',
        ),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Controles de reproducción', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Acaplayer publica los controles igual que cualquier app de música; dónde se ven depende del teléfono.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 12),
          for (final (icon, title, body) in steps)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(icon, color: AppPalette.accentOnOf(context)),
              title: Text(title),
              subtitle: Text(body),
              isThreeLine: true,
            ),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 6, children: [
            FilledButton.tonalIcon(
              onPressed: service.openChannelSettings,
              icon: const Icon(Icons.notifications_outlined),
              label: const Text('Notificaciones de la app'),
            ),
            if (!status.batteryUnrestricted)
              OutlinedButton.icon(
                onPressed: service.openBatterySettings,
                icon: const Icon(Icons.battery_saver_outlined),
                label: const Text('Batería'),
              ),
          ]),
        ]),
      ),
    );
  }
}
