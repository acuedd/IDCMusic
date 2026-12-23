import 'dart:io';

import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/base_repository.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/marquee_widget.dart';
import 'package:church_of_christ/ui/widgets/player_carousel.dart';
import 'package:church_of_christ/ui/widgets/song_list_carrousel.dart';
import 'package:church_of_christ/utils/anims/player_anim.dart';
import 'package:church_of_christ/ui/widgets/playlists/add_to_playlist_sheet.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/ui/widgets/download_feedback.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:provider/provider.dart';

class PlayPage extends StatefulWidget {
  final bool nowPlay;

  const PlayPage({super.key, this.nowPlay = false});

  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> with TickerProviderStateMixin {
  late final AnimationController controllerPlayer;
  late final Animation<double> animationPlayer;
  final _commonTween = Tween<double>(begin: 0.0, end: 1.0);
  Future<Map<dynamic, dynamic>>? _annotations;
  String? _annotationsFor;

  @override
  void initState() {
    super.initState();
    controllerPlayer =
        AnimationController(duration: const Duration(milliseconds: 15000), vsync: this);
    animationPlayer = CurvedAnimation(parent: controllerPlayer, curve: Curves.linear);
    animationPlayer.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        controllerPlayer.repeat();
      } else if (status == AnimationStatus.dismissed) {
        controllerPlayer.forward();
      }
    });
  }

  @override
  void dispose() {
    controllerPlayer.dispose();
    super.dispose();
  }

  /// Las anotaciones se piden una vez por canción, no en cada rebuild.
  Future<Map<dynamic, dynamic>> _annotationsOf(Song song) {
    final id = '${song.songid}';
    if (_annotations == null || _annotationsFor != id) {
      _annotationsFor = id;
      _annotations = BaseRepository.fetchAnnotations(idResource: id);
    }
    return _annotations!;
  }

  @override
  Widget build(BuildContext context) {
    final songModel = Provider.of<SongModel>(context);
    final downloadModel = Provider.of<DownloadModel>(context);
    final favouriteModel = Provider.of<FavoriteModel>(context);
    final song = songModel.currentSongOrNull;
    if (song == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(children: [
            AppBarCarrousel(title: "", iconBottom: true, trailing: const _PlayerMenu()),
            const Expanded(child: Center(child: Text('No hay nada en reproducción'))),
          ]),
        ),
      );
    }
    controllerPlayer.stop(canceled: false);
    final accent = Theme.of(context).colorScheme.secondary;

    // Ajuste de espacios según la altura de pantalla.
    final screenHeight = MediaQuery.of(context).size.height;
    double screenAspectRatio = 0;
    if (screenHeight > 800) {
      screenAspectRatio = 0.03;
    } else if (screenHeight >= 600) {
      screenAspectRatio = 0.02;
    } else {
      screenAspectRatio = 0.01;
    }

    final muted = AppPalette.mutedOf(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              AppBarCarrousel(title: "", iconBottom: true, trailing: const _PlayerMenu()),
              SizedBox(height: screenHeight * screenAspectRatio),
              RotatePlayer(animation: _commonTween.animate(controllerPlayer)),
              SizedBox(height: screenHeight * screenAspectRatio),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: <Widget>[
                  Theme(
                    data: Theme.of(context).copyWith(canvasColor: Colors.transparent),
                    child: const ModalTrigger(),
                  ),
                  IconButton(
                    onPressed: () => favouriteModel.collect(song),
                    icon: favouriteModel.isCollect(song)
                        ? Icon(Icons.favorite, size: 25.0, color: accent)
                        : Icon(Icons.favorite_border, size: 25.0, color: muted),
                  ),
                  if (LocalSongsModel.isLocal(song))
                    IconButton(
                      tooltip: 'Archivo local',
                      onPressed: null,
                      icon: Icon(Icons.sd_storage_outlined, size: 25.0, color: muted),
                    )
                  else if (!Platform.isIOS)
                    IconButton(
                      onPressed: () => downloadWithFeedback(context, downloadModel, song),
                      icon: downloadModel.isDownloading(song)
                          ? const SizedBox(
                              width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : downloadModel.isDownload(song)
                              ? Icon(Icons.cloud_done, size: 25.0, color: AppPalette.successOf(context))
                              : Icon(Icons.cloud_download, size: 25.0, color: muted),
                    ),
                  IconButton(
                    tooltip: 'Agregar a lista',
                    onPressed: () => AddToPlaylistSheet.show(context, song),
                    icon: Icon(Icons.playlist_add, size: 25.0, color: muted),
                  ),
                  IconButton(
                    onPressed: () => Utils.share(song),
                    icon: Icon(Icons.share_rounded, size: 25.0, color: muted),
                  ),
                ],
              ),
              SizedBox(height: screenHeight * 0.02),
              Text(song.author ?? '', style: TextStyle(color: muted, fontSize: 15.0)),
              SizedBox(height: screenHeight * 0.01),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: MarqueeWidget(
                  direction: Axis.horizontal,
                  child: Text(song.title ?? '', style: GetTextStyle.L(context)),
                ),
              ),
              Text('${song.name_collection ?? ''}', style: GetTextStyle.M(context)),
              Player(
                songData: songModel,
                downloadData: downloadModel,
                nowPlay: widget.nowPlay,
              ),
              FutureBuilder<Map<dynamic, dynamic>>(
                future: _annotationsOf(song),
                builder: (context, snapshot) {
                  final data = snapshot.data;
                  if (data == null || data["valido"] != 1 || data["first_annotation"] == null) {
                    return const SizedBox.shrink();
                  }
                  final annotation = data["first_annotation"]
                      .toString()
                      .replaceAll("\\n", "\n")
                      .replaceFirst(RegExp(r'^\s*#{1,3}\s*Letra\s*\n', caseSensitive: false), '')
                      .trim();
                  final theme = Theme.of(context);
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppPalette.surface2Of(context),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('LETRA',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1,
                                  color: muted)),
                          const SizedBox(height: 6),
                          MarkdownBody(
                            data: annotation,
                            styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
                              blockSpacing: 10,
                              h2: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: theme.textTheme.titleLarge?.color,
                              ),
                              p: TextStyle(fontSize: 15, height: 1.45, color: theme.textTheme.bodyMedium?.color),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ModalTrigger extends StatelessWidget {
  const ModalTrigger({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Cola de reproducción',
      onPressed: () => SongListCarousel.show(context),
      icon: Icon(Icons.queue_music, size: 25.0, color: AppPalette.mutedOf(context)),
    );
  }
}

/// Menú "⋮" del reproductor: temporizador de apagado.
class _PlayerMenu extends StatelessWidget {
  const _PlayerMenu();

  static const _options = <(int, String)>[
    (15, '15 minutos'),
    (30, '30 minutos'),
    (45, '45 minutos'),
    (60, '1 hora'),
  ];

  /// Valores del menú para la velocidad (1075 → 0.75×, 1100 → 1.0×…), lejos
  /// de los minutos del temporizador.
  static int _speedValue(double speed) => 1000 + (speed * 100).round();
  static double _speedOf(int value) => (value - 1000) / 100;
  static String _speedLabel(double speed) =>
      '${speed == speed.roundToDouble() ? speed.toStringAsFixed(1) : speed.toString()}×';

  @override
  Widget build(BuildContext context) {
    final songModel = context.read<SongModel>();
    final muted = AppPalette.mutedOf(context);
    return ValueListenableBuilder<Duration?>(
      valueListenable: songModel.sleepRemaining,
      builder: (context, left, _) {
        return PopupMenuButton<int>(
          tooltip: 'Más opciones',
          icon: Icon(left == null ? Icons.more_vert : Icons.bedtime, color: left == null ? muted : AppPalette.accentOnOf(context)),
          onSelected: (minutes) {
            if (minutes > 1000) {
              songModel.setSpeed(_speedOf(minutes));
            } else if (minutes == 0) {
              songModel.cancelSleepTimer();
            } else {
              songModel.startSleepTimer(Duration(minutes: minutes));
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem<int>(
              enabled: false,
              child: Text(
                left == null ? 'Temporizador de apagado' : 'Se pausa en ${_fmt(left)}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: muted),
              ),
            ),
            for (final o in _options) PopupMenuItem<int>(value: o.$1, child: Text(o.$2)),
            if (left != null) const PopupMenuItem<int>(value: 0, child: Text('Cancelar temporizador')),
            const PopupMenuDivider(),
            PopupMenuItem<int>(
              enabled: false,
              child: Text(
                'Velocidad: ${_speedLabel(songModel.speed)}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: muted),
              ),
            ),
            for (final v in SongModel.speeds)
              PopupMenuItem<int>(
                value: _speedValue(v),
                child: Row(
                  children: [
                    Expanded(child: Text(v == 1.0 ? 'Normal (1.0×)' : _speedLabel(v))),
                    if (v == songModel.speed) Icon(Icons.check, size: 18, color: AppPalette.accentOnOf(context)),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
