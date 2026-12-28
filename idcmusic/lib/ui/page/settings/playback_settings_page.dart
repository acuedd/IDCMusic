import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/playback_controls_service.dart';
import 'package:church_of_christ/ui/page/equalizer_page.dart';
import 'package:church_of_christ/ui/page/settings/settings_scaffold.dart';
import 'package:church_of_christ/ui/widgets/crossfade_sheet.dart';
import 'package:church_of_christ/ui/widgets/playback_controls_tile.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/ui/widgets/sleep_timer_sheet.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Ajustes › Reproducción: temporizador, auriculares, fundido, ecualizador y radio.
class PlaybackSettingsPage extends StatelessWidget {
  const PlaybackSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final songModel = context.watch<SongModel>();
    return SettingsScaffold(title: 'Reproducción', children: [
      SettingsGroup(children: [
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
          subtitle: Text(!songModel.crossfadeAllowed
              ? kCrossfadeUnavailable
              : songModel.crossfadeSeconds == 0
                  ? 'Apagado · las canciones ya se encadenan sin silencios'
                  : '${crossfadeLabel(songModel.crossfadeSeconds)} · suaviza el cambio de canción'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => CrossfadeSheet.show(context),
        ),
        if (!AppPlatform.isWeb && songModel.equalizer != null)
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
        if (AppPlatform.isAndroid)
          PlaybackControlsTile(service: context.read<PlaybackControlsService>()),
        SwitchListTile(
          secondary: const LeadIcon(Icons.radio_outlined, Color(0xFF26A69A)),
          title: const Text('Seguir con canciones parecidas al terminar la cola'),
          subtitle: const Text('Radio: mismo artista, álbum o tema'),
          value: songModel.radioEnabled,
          onChanged: songModel.setRadioEnabled,
        ),
      ]),
    ]);
  }
}

String _fmt(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
