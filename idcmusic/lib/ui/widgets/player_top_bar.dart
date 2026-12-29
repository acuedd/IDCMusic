import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/page/equalizer_page.dart';
import 'package:church_of_christ/ui/widgets/loop_sheet.dart';
import 'package:church_of_christ/ui/widgets/player_hero.dart';
import 'package:church_of_christ/ui/widgets/sleep_timer_sheet.dart';
import 'package:church_of_christ/ui/widgets/speed_sheet.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Cabecera del reproductor: cerrar, nombre del álbum y menú.
class PlayerTopBar extends StatelessWidget {
  final String label;

  /// Temporizador y práctica; falso si ya van en la fila de acciones.
  final bool showTools;
  const PlayerTopBar({super.key, required this.label, this.showTools = true});

  @override
  Widget build(BuildContext context) {
    final foreground = PlayerHero.foregroundOn(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Cerrar',
            iconSize: 34,
            color: foreground,
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: foreground.withAlpha(215)),
            ),
          ),
          if (showTools) const _PracticeButton(),
          PlayerMenu(onImage: true, showTimer: showTools),
        ],
      ),
    );
  }
}

/// «Practicar»: solo con pistas Vox Estudio; abre el modo práctica coral
/// con la voz que suena.
class _PracticeButton extends StatelessWidget {
  const _PracticeButton();

  @override
  Widget build(BuildContext context) {
    final song = context.select<SongModel, Song?>((m) => m.currentSongOrNull);
    if (song == null || !song.isChoralPractice) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Practicar (modo coral)',
      color: PlayerHero.foregroundOn(context),
      icon: const Icon(Icons.record_voice_over_outlined),
      onPressed: () => openChoralPractice(context, song),
    );
  }
}

/// Abre la práctica coral con la voz de [song]; nada si no es Vox Estudio.
void openChoralPractice(BuildContext context, Song song) {
  List<Song> catalog;
  try {
    catalog = context.read<HomeModel>().catalog.choralSongs;
  } on ProviderNotFoundException {
    catalog = const [];
  }
  final choral = ChoralSongs.of(song, catalog);
  if (choral != null) ChoralPracticePage.open(context, choral, initial: choral.trackOf(song));
}

/// Tiempo que queda del temporizador: «12:05».
String sleepTimeLeft(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Controles de la barra superior del reproductor: temporizador (reloj) y
/// menú "⋮" con la velocidad y el ecualizador.
class PlayerMenu extends StatelessWidget {
  /// En la cabecera del reproductor, el color de su texto; en la pantalla vacía, gris.
  final bool onImage;
  final bool showTimer;
  const PlayerMenu({super.key, this.onImage = false, this.showTimer = true});

  @override
  Widget build(BuildContext context) {
    final color = onImage ? PlayerHero.foregroundOn(context) : AppPalette.mutedOf(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [if (showTimer) _SleepTimerButton(color: color), _SpeedMenu(color: color)]);
  }
}

/// Botón de reloj: abre la hoja del temporizador; mientras corre muestra el
/// tiempo restante en el color de acento.
class _SleepTimerButton extends StatelessWidget {
  final Color color;
  const _SleepTimerButton({required this.color});

  @override
  Widget build(BuildContext context) {
    final songModel = context.read<SongModel>();
    final muted = color;
    final accent = AppPalette.accentOnOf(context);
    return ValueListenableBuilder<Duration?>(
      valueListenable: songModel.sleepRemaining,
      builder: (context, left, _) {
        if (left == null) {
          return IconButton(
            tooltip: 'Temporizador de apagado',
            icon: Icon(Icons.schedule, color: muted),
            onPressed: () => SleepTimerSheet.show(context),
          );
        }
        return Tooltip(
          message: 'Temporizador activo',
          child: TextButton.icon(
          onPressed: () => SleepTimerSheet.show(context),
          style: TextButton.styleFrom(foregroundColor: accent, padding: const EdgeInsets.symmetric(horizontal: 10)),
          icon: const Icon(Icons.bedtime, size: 20),
          label: Text(sleepTimeLeft(left), style: const TextStyle(fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()])),
          ),
        );
      },
    );
  }
}

/// Menú "⋮": velocidad y tono, tramo A–B y ecualizador.
class _SpeedMenu extends StatelessWidget {
  final Color color;
  const _SpeedMenu({required this.color});

  @override
  Widget build(BuildContext context) {
    final songModel = context.watch<SongModel>();
    final muted = AppPalette.mutedOf(context);
    final pitch = songModel.pitch;
    final pitchSuffix = pitch == 0 ? '' : ' · Tono: ${pitch > 0 ? '+' : '−'}${pitch.abs()}';
    return PopupMenuButton<String>(
      tooltip: 'Más opciones',
      icon: Icon(Icons.more_vert, color: color),
      onSelected: (v) {
        if (v == 'speed') SpeedSheet.show(context);
        if (v == 'loop') LoopSheet.show(context);
        if (v == 'eq') EqualizerPage.open(context, showMiniPlayer: false);
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          value: 'speed',
          child: Row(children: [
            Icon(Icons.speed, size: 20, color: muted),
            const SizedBox(width: 12),
            Expanded(child: Text('Velocidad: ${speedLabel(songModel.speed)}$pitchSuffix')),
          ]),
        ),
        PopupMenuItem<String>(
          value: 'loop',
          child: Row(children: [
            Icon(Icons.repeat, size: 20, color: muted),
            const SizedBox(width: 12),
            Expanded(child: Text(songModel.loopActive ? 'Tramo A–B activo' : 'Repetir tramo A–B')),
          ]),
        ),
        if (songModel.equalizer != null)
          PopupMenuItem<String>(
            value: 'eq',
            child: Row(children: [
              Icon(Icons.equalizer, size: 20, color: muted),
              const SizedBox(width: 12),
              const Expanded(child: Text('Ecualizador')),
            ]),
          ),
      ],
    );
  }
}
