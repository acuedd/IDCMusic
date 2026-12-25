import 'dart:io';

import 'package:church_of_christ/ui/widgets/empty_state.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/ui/widgets/song_list_controls.dart';
import 'package:church_of_christ/ui/widgets/tab_switcher.dart';
import 'package:flutter/material.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

class MusicPage extends StatefulWidget {
  const MusicPage({super.key});

  @override
  _MusicPageState createState() => _MusicPageState();
}

class _MusicPageState extends State<MusicPage>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late AnimationController controllerRecord;
  late Animation<double> animationRecord;
  final _commonTween = new Tween<double>(begin: 0.0, end: 1.0);

  @override
  void initState() {
    super.initState();
    loadData();

    controllerRecord = new AnimationController(
        duration: const Duration(milliseconds: 15000), vsync: this);
    animationRecord =
        new CurvedAnimation(parent: controllerRecord, curve: Curves.linear);
    animationRecord.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        controllerRecord.repeat();
      } else if (status == AnimationStatus.dismissed) {
        controllerRecord.forward();
      }
    });
  }

  loadData() async {
    final dir = await getApplicationDocumentsDirectory();
    List<FileSystemEntity> files = dir.listSync();
    for (var file in files) {
      //print(file.path);
    }
    setState(() {});
  }

  @override
  void dispose() {
    controllerRecord.dispose();
    super.dispose();
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    DownloadModel downloadModel = Provider.of(context);
    SongModel songModel = Provider.of(context);
    if (songModel.isPlaying && !MediaQuery.disableAnimationsOf(context)) {
      controllerRecord.forward();
    } else {
      controllerRecord.stop(canceled: false);
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Text("Descargas",
                  style: TextStyle(
                      fontSize: 22.0,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2)),
            ),
            Expanded(
              child: downloadModel.downloadSong.length == 0
                  ? const EmptyState(
                      icon: Icons.cloud_download_outlined,
                      title: 'Aún no tienes descargas',
                      message: 'Descarga canciones con el icono de nube en cualquier lista',
                      action: ExploreCatalogButton(),
                    )
                  : SongListFilter(
                      screenKey: 'downloads',
                      songs: List<Song>.from(downloadModel.downloadSong),
                      showDownloaded: false,
                      showText: downloadModel.downloadSong.length > 8,
                      builder: (context, visible, controls) =>
                          Column(children: [
                        controls,
                        Expanded(
                            child: ListView.builder(
                          itemCount: visible.length,
                          itemBuilder: (BuildContext context, int index) {
                            Song data = visible[index];
                            return Dismissible(
                              key: ValueKey('dl-${data.songid}'),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 24),
                                color: Colors.redAccent.withAlpha(140),
                                child: const Icon(Icons.delete_outline,
                                    color: Colors.white),
                              ),
                              // Borrar el archivo no se puede deshacer: se confirma.
                              confirmDismiss: (_) async {
                                Haptics.select();
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('¿Eliminar descarga?'),
                                    content: Text(
                                        '"${data.title ?? ''}" se borrará del teléfono.'),
                                    actions: [
                                      TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, false),
                                          child: const Text('Cancelar')),
                                      TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, true),
                                          child: const Text('Eliminar')),
                                    ],
                                  ),
                                );
                                return ok == true;
                              },
                              onDismissed: (_) =>
                                  downloadModel.removeFile(data),
                              child: SongItem(
                                  song: data, songs: visible, index: index),
                            );
                          },
                        )),
                      ]),
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomAppBar(
        child: PlayerWidget(songModel),
      ),
    );
  }
}
