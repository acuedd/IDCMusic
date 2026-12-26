

import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/provider/provider_widget.dart';
import 'package:church_of_christ/provider/view_state_widget.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/loader.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/ui/widgets/song_list_controls.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';

class SongsAllCarousel extends StatefulWidget{
  final bool recently;
  final String strTitle;
  const SongsAllCarousel({super.key, this.recently = false, this.strTitle = "Todas las canciones"});

  @override
  State<SongsAllCarousel> createState() => _SongsAllCarouselState();
}

class _SongsAllCarouselState extends State<SongsAllCarousel>{

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ReadableWidth(child: SafeArea( 
        child: Column( 
          children: <Widget>[
            AppBarCarrousel(title: widget.strTitle, iconBottom: true,), 
            Expanded( 
              child: ProviderWidget<SongListModel>( 
                onModelReady: (model) async{
                  await model.initData();
                },
                model: SongListModel(recently: widget.recently),
                builder: (context, model,child){
                  List<Song> mylist = withoutChoral(convertResponseToListSong(model.list["resources"] ?? []));
                  if(model.busy){
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Center(child: Text("Cargando..."),),
                        Loader(),
                      ],
                    );
                  }
                  else if(model.error && model.list["valido"] == 0){
                    return ViewStateEmptyWidget(onPressed: () => model.initData());
                  }

                  return SongListFilter(
                    screenKey: widget.recently ? 'songs_recent' : 'songs_all',
                    songs: mylist,
                    builder: (context, visible, controls) => Column(children: [
                      controls,
                      Expanded(
                        child: SmartRefresher(
                          controller: model.refreshController,
                          header: WaterDropHeader(),
                          enablePullUp: true,
                          onRefresh: () async {
                            await model.refresh();
                            if (context.mounted) model.showErrorMessage(context);
                          },
                          child: ListView.builder(
                            itemCount: visible.length,
                            itemBuilder: (context, index) =>
                                SongItem(song: visible[index], songs: visible, index: index),
                          ),
                        ),
                      ),
                    ]),
                  );
                },
              ),
            )
          ],
        ),
      )),
    );
  }
}