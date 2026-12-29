import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Por qué no se puede elegir el fundido en un teléfono lento.
const kCrossfadeUnavailable = 'No disponible en modo ligero';

String crossfadeLabel(int seconds) => seconds == 0 ? 'Apagado' : '$seconds s';

/// Elegir la duración del fundido entre canciones.
class CrossfadeSheet extends StatelessWidget {
  const CrossfadeSheet({super.key});

  static Future<void> show(BuildContext context) {
    final songModel = context.read<SongModel>();
    return showGlassSheet<void>(
      context,
      builder: (_) => ChangeNotifierProvider.value(value: songModel, child: const CrossfadeSheet()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final songModel = context.watch<SongModel>();
    final muted = AppPalette.mutedOf(context);
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 8),
              child: Row(children: [
                Icon(Icons.blur_linear, color: AppPalette.accentOnOf(context)),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text('Fundido entre canciones', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Las canciones ya se encadenan sin silencios. El fundido baja el volumen durante '
                'los últimos segundos de cada una y lo recupera enseguida al empezar la siguiente. '
                'Se nota cuando la canción avanza sola, no al saltar con «siguiente».',
                style: TextStyle(fontSize: 13.5, color: muted),
              ),
            ),
            if (!songModel.crossfadeAllowed)
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(kCrossfadeUnavailable, style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            RadioGroup<int>(
              groupValue: songModel.crossfadeSeconds,
              onChanged: (v) {
                if (v == null) return;
                songModel.setCrossfade(v);
                Navigator.pop(context);
              },
              child: Column(children: [
                for (final s in SongModel.crossfadeOptions)
                  RadioListTile<int>(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    value: s,
                    enabled: songModel.crossfadeAllowed,
                    title: Text(crossfadeLabel(s)),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
