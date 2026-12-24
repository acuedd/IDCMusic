

import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/provider/provider_widget.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/loader.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/ui/widgets/labeled_action_button.dart';
import 'package:flutter/material.dart';

class ArtistCarousel extends StatefulWidget{
  final String? input;

  const ArtistCarousel({super.key, this.input});

  @override
  _ArtistCarouselState createState() => _ArtistCarouselState();
}

class _ArtistCarouselState extends State<ArtistCarousel>{

  @override
  Widget build(BuildContext context) {
    
    return ProviderWidget<AuthorsListModel>(  
      onModelReady: (model) async{
        await model.initData();
      },
      model: AuthorsListModel(input: widget.input),
      builder: (context, model, child){
        List<Song> mylist = withoutChoral(convertResponseToListSong(model.list["resources"] ?? []));
        return mylist.length == 0
        ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Center(child: Text("Cargando..."),),
                Loader(),
              ],
            )
          : Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(children: [
                  Expanded(
                    child: LabeledActionButton(
              onPressed: () => SongListPage.play(context, mylist),
              icon: Icons.play_arrow,
              label: 'Reproducir',
            ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LabeledActionButton(
              onPressed: () => SongListPage.play(context, mylist, shuffle: true),
              icon: Icons.shuffle,
              label: 'Aleatorio',
            ),
                  ),
                ]),
              ),
              Container( 
                child: ListView.builder(
                  shrinkWrap: true,
                  physics: new NeverScrollableScrollPhysics(),
                  scrollDirection: Axis.vertical,
                  itemCount: mylist.length,
                  itemBuilder: (BuildContext context, int index){              
                    Song data = mylist[index];           
                    return SongItem(song: data,index: index, songs: mylist, notShowImage: true,);
                  }
                ),
              )
            ],
          );   
      },
    );
  }
}