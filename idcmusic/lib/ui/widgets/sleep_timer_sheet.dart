import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Hoja inferior para elegir el temporizador de apagado (o cancelarlo).
class SleepTimerSheet extends StatelessWidget {
  const SleepTimerSheet({super.key});

  static const options = <(int, String)>[
    (15, '15 minutos'),
    (30, '30 minutos'),
    (45, '45 minutos'),
    (60, '1 hora'),
  ];

  static Future<void> show(BuildContext context) {
    final songModel = context.read<SongModel>();
    return showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => ChangeNotifierProvider.value(value: songModel, child: const SleepTimerSheet()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final songModel = context.read<SongModel>();
    final muted = AppPalette.mutedOf(context);
    return SafeArea(
      child: ValueListenableBuilder<Duration?>(
        valueListenable: songModel.sleepRemaining,
        builder: (context, left, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
              child: Row(
                children: [
                  Icon(Icons.bedtime_outlined, color: AppPalette.accentOnOf(context)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      left == null ? 'Temporizador de apagado' : 'Se pausa en ${_fmt(left)}',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('La música se pausa cuando pase el tiempo elegido.',
                    style: TextStyle(fontSize: 13.5, color: muted)),
              ),
            ),
            for (final o in options)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                title: Text(o.$2),
                onTap: () {
                  songModel.startSleepTimer(Duration(minutes: o.$1));
                  Navigator.pop(context);
                },
              ),
            if (left != null)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                leading: Icon(Icons.close, color: muted),
                title: const Text('Cancelar temporizador'),
                onTap: () {
                  songModel.cancelSleepTimer();
                  Navigator.pop(context);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

String _fmt(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
