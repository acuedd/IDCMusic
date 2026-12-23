import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:provider/provider.dart';

class SongListCarousel extends StatefulWidget{
  const SongListCarousel({super.key});

  @override
  _ForYouCarouselState createState() => _ForYouCarouselState();
}

class _ForYouCarouselState extends State<SongListCarousel>{
  Widget _buildSongItem(Song data, int index){
    FavoriteModel favoriteModel = Provider.of<FavoriteModel>(context);
    SongModel songModel = Provider.of<SongModel>(context);
    return data.songid == songModel.currentSongOrNull?.songid
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20.0),
              child: Container(
                padding: EdgeInsets.all(10),
                color: Theme.of(context).colorScheme.secondary.withAlpha(90),
                child: Row(
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12.0),
                      child: Container(
                        width: 50,
                        height: 50,
                        child: Utils.image(data.pic) //Image.network(data.pic),
                      ),
                    ),
                    SizedBox(width: 20.0,),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            data.title ?? '',
                            style: data.url == null
                              ? TextStyle(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w600,
                                  color: Colors.grey,
                                )
                              : TextStyle(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w600,
                              ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 10,),
                          Text(
                            data.author ?? '',
                            style: data.url == null
                                ? TextStyle(
                              fontSize: 10.0,
                              color: Colors.grey,
                            )
                                : TextStyle(
                              fontSize: 10.0,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.pause,
                        size: 20.0,
                      ),
                      onPressed: () => favoriteModel.collect(data)
                    ),
                  ],
                ),
              ),
            ),
          )
        : Padding(
          padding: const EdgeInsets.symmetric(vertical: 10.0, horizontal: 30.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,        
            mainAxisSize: MainAxisSize.max,
            children: <Widget>[
              Expanded(
                child: InkWell( 
                  onTap: (){
                    if(null != data.url){
                      songModel.setCurrentIndex(index);
                      songModel.setPlayNow(true);
                      songModel.playNowIndex();
                      Future.delayed(Duration(milliseconds: 100), () {
                        songModel.setPlayNow(false);
                      });
                    }
                  }, 
                  child: Row(  
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12.0),
                        child: Container(
                          width: 50, height: 50, child: Utils.image(data.pic),
                        ),
                      ),
                      SizedBox(width: 20.0,),
                      Expanded(
                        child:Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              data.title ?? '',
                              style: data.url == null
                                  ? TextStyle(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey,
                              )
                                  : TextStyle(
                                fontSize: 12.0,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            SizedBox(
                              height: 10,
                            ),
                            Text(
                              data.author ?? '',
                              style: data.url == null
                                  ? TextStyle(
                                fontSize: 10.0,
                                color: Colors.grey,
                              )
                                  : TextStyle(
                                fontSize: 10.0,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ]),
                      ),                      
                    ]
                  )
                )
              ),                            
              IconButton(
                  onPressed: () => favoriteModel.collect(data),
                  icon: data.url == null
                    ? Icon(
                        Icons.favorite_border,
                        color: Color(0xFFE0E0E0),
                        size: 20.0,
                      )
                      : favoriteModel.isCollect(data)
                      ? Icon(
                          Icons.favorite,
                          color: Theme.of(context).colorScheme.secondary,
                          size: 20.0,
                        )
                      : Icon(
                    Icons.favorite_border,
                    size: 20.0,
                  )),
            ],
          ) ,
        );
  }

  @override
  Widget build(BuildContext context) {
    SongModel songModel = Provider.of<SongModel>(context);
    return Expanded(
      child: ListView.builder(
        scrollDirection: Axis.vertical,
        itemCount: songModel.songs.length,
        itemBuilder: (BuildContext context, int index){
          Song data = songModel.songs[index];
          return _buildSongItem(data, index);
        },
      ),
    );
  }
}