

import 'package:church_of_christ/utils/downloads_flag.dart';

import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/local_songs_model.dart';
import 'package:church_of_christ/ui/page/choral_songs_page.dart';
import 'package:church_of_christ/ui/page/player_page.dart';
import 'package:church_of_christ/ui/widgets/song_actions_sheet.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/ui/widgets/download_feedback.dart';
import 'package:flutter/material.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:provider/provider.dart';

class SongItem extends StatelessWidget{
  final Song song; 
  final int index;
  final List<Song> songs;
  final bool notShowImage;

  /// Línea extra bajo el artista (p. ej. el fragmento de letra que coincide).
  final String? subtitle;

  const SongItem({super.key, required this.song, required this.songs, this.index = 0, this.notShowImage = false, this.subtitle});

  /// Avisa de cada build de una fila, para probar qué se redibuja.
  @visibleForTesting
  static void Function(Song song)? debugOnBuild;

  Widget _buildSongItem(BuildContext context){
    // Solo el estado de esta canción: un cambio en otra no redibuja la fila.
    final isFav = context.select<FavoriteModel, bool>((m) => m.isCollect(song));
    final isDownloaded = context.select<DownloadModel, bool>((m) => m.isDownload(song));
    final downloading = context.select<DownloadModel, bool>((m) => m.isDownloading(song));
    final progress = context.select<DownloadModel, double?>((m) => m.progressOf(song));
    int showIndex = index+1;
    // Pistas vox estudio: «Voz · Canto» en vez del título crudo (que no cambia).
    final choral = song.choralTrack;
    
    return Padding( 
      padding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 20.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,        
        mainAxisSize: MainAxisSize.max,
        children: <Widget>[          
          Expanded(
            child: InkWell( 
              onLongPress: () => SongActionsSheet.show(context, song, songs: songs, index: index),
              onTap: (){
                if(null != song.url){
                  SongModel songModel = Provider.of<SongModel>(context, listen: false);
                  songModel.setSongs(songs, context);
                  songModel.setCurrentIndex(index);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PlayPage(
                        nowPlay: true,
                      ),
                    ),
                  );
                }
              },
              child: Row(                
                children: [
                  (notShowImage)
                    ? ClipRRect( 
                        borderRadius: BorderRadius.circular(12.0),
                        child: Container( 
                          decoration: BoxDecoration( 
                            color: Theme.of(context).colorScheme.secondary.withAlpha(30), 
                          ),
                          width: 50,
                          height: 50,
                          child: Center( 
                            child: Text( '$showIndex', 
                              style: TextStyle( 
                                color: Theme.of(context).colorScheme.secondary, 
                              ),
                            ),
                          ),
                        ),
                      )
                    : Stack( 
                      children: <Widget>[
                        CoverArt(
                          imageUrl: song.pic,
                          label: song.name_collection ?? song.title ?? '',
                          seed: song.name_collection ?? song.songid,
                          size: 48,
                          radius: 10,
                        ),                        
                      ],
                    ),
                    SizedBox(width: 14.0,),           
                    Expanded( 
                      child: Column( 
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text( 
                            choral != null ? '${choral.voice} · ${choral.songTitle}' : song.title ?? '', 
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                          ), 
                          SizedBox(height: 3.0,),
                          Row(children: [
                            if (choral != null) ...[const ChoralBadge(), const SizedBox(width: 6)],
                            Flexible(
                              child: Text(
                                song.author ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context)),
                              ),
                            ),
                            const SizedBox(width: 6),
                            SongRatingStars(song: song),
                          ]),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: AppPalette.mutedOf(context)),
                            ),
                        ],
                      ),
                    ),  
                ],
              ),
            ),
          ),
                 
          IconButton(
            tooltip: isFav ? 'Quitar de favoritas' : 'Agregar a favoritas',
            onPressed: () => context.read<FavoriteModel>().collect(song),
            icon: song.url == null
                  ? Icon(
                      Icons.favorite_border,
                      color: Colors.grey,
                      size: 20.0,
                    )
                  : isFav
                      ? Icon(
                          Icons.favorite,
                          color: Theme.of(context).colorScheme.secondary,
                          size: 20.0,
                        )
                      : Icon(
                          Icons.favorite_border,
                          size: 20.0,
                        ),
          ),
          // Un archivo importado ya está en el teléfono: no hay nada que descargar.
          if (LocalSongsModel.isLocal(song))
            Padding(
              padding: const EdgeInsets.all(14),
              child: Tooltip(
                message: 'Archivo local',
                child: Icon(Icons.sd_storage_outlined, size: 20.0, color: AppPalette.mutedOf(context)),
              ),
            )
          else if(kDownloadsEnabled)
            IconButton(
              tooltip: isDownloaded ? 'Descargada' : 'Descargar',
              onPressed: () async{
                await downloadWithFeedback(context, context.read<DownloadModel>(), song);
              }, 
              icon: downloading
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      value: progress,
                      color: Theme.of(context).colorScheme.secondary,
                      backgroundColor: Theme.of(context).colorScheme.secondary.withAlpha(60),
                    ),
                  )
                : isDownloaded
                    ? Icon(
                        Icons.cloud_done,
                        color: AppPalette.successOf(context),
                        size: 20.0,
                      )
                    : Icon(
                        Icons.cloud_download,
                        size: 20.0,
                      ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    debugOnBuild?.call(song);
    // Capa propia: el avance de descarga o el corazón de una fila no obliga
    // a rasterizar de nuevo las filas vecinas.
    return RepaintBoundary(child: _buildSongItem(context));
  }
}