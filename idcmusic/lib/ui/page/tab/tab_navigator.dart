import 'dart:io';

import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/provider/provider_widget.dart';
import 'package:church_of_christ/ui/page/tab/download_page.dart';
import 'package:church_of_christ/ui/page/tab/favorite_page.dart';
import 'package:church_of_christ/ui/page/tab/home_page.dart';
import 'package:church_of_christ/ui/page/tab/playlists_page.dart';
import 'package:church_of_christ/ui/page/tab/settings_page.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

class Tabnavigator extends StatefulWidget{
  const Tabnavigator({super.key});

  @override
  _TabNavigatorState createState() => _TabNavigatorState();
}

class _TabNavigatorState extends State<Tabnavigator>{
  var _pageController = PageController();
  int _selectedIndex = 0;

  List<Widget> pages = <Widget>[ 
    HomePage(),
    MusicPage(),
    FavoritePage(),
    PlaylistsPage(),
    SettingsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    if(Platform.isIOS){
      pages = <Widget>[ 
        HomePage(),
        FavoritePage(),
        PlaylistsPage(),
        SettingsPage(),
      ];
    }

    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle( 
      statusBarColor: Colors.transparent, 
      statusBarBrightness: Theme.of(context).brightness == Brightness.dark 
        ? Brightness.dark 
        : Brightness.light
    ));

    FavoriteModel favoriteModel = Provider.of(context);
    DownloadModel downloadModel = Provider.of(context);
    
    return Scaffold(
      body: ProviderWidget2<FavoriteListModel, DownloadListModel>( 
        onModelReady: (favoriteListModel, downloadListModel) async {
            await favoriteListModel.initData();
            await downloadListModel.initData();
          },
        model1: FavoriteListModel(favoriteModel: favoriteModel),
        model2: DownloadListModel(downloadModel: downloadModel),
        builder: (context, model1, model2, child) {
            return PageView.builder(
              itemBuilder: (ctx, index) => pages[index],
              itemCount: pages.length,
              controller: _pageController,
              physics: NeverScrollableScrollPhysics(),
              onPageChanged: (index) {
                setState(() {
                  _selectedIndex = index;
                });
              },
            );
          }),
      bottomNavigationBar: Container(
        padding: EdgeInsets.all(5.0),
        decoration: BoxDecoration( 
          color: Theme.of(context).colorScheme.secondary, 
        ),
        child: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: _selectedIndex,
          backgroundColor: Colors.transparent,
          elevation: 0,
          selectedItemColor: Colors.white,
          unselectedItemColor: Colors.white,
          selectedLabelStyle: TextStyle(color: Colors.white),
          unselectedLabelStyle: TextStyle(color: Colors.white),
          onTap: (int index){
            _pageController.jumpToPage(index);
          },
          items: <BottomNavigationBarItem>[
            BottomNavigationBarItem(
              icon: Icon(Icons.music_note, size: 25.0),
              activeIcon: Icon(Icons.music_note, size: 25.0, color: Colors.white),
              label: "En línea",
            ),
            if(!Platform.isIOS)
              BottomNavigationBarItem(
                icon: Icon(Icons.file_download, size: 25.0),
                activeIcon: Icon(Icons.file_download, size: 25.0, color: Colors.white),
                label: "Descargas",
              ),
            BottomNavigationBarItem(
              icon: Icon(Icons.favorite, size: 25.0),
              activeIcon: Icon(Icons.favorite, size: 25.0, color: Colors.white),
              label: "Favoritas",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.queue_music, size: 25.0),
              activeIcon: Icon(Icons.queue_music, size: 25.0, color: Colors.white),
              label: "Listas",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.settings, size: 25.0),
              activeIcon: Icon(Icons.settings, size: 25.0, color: Colors.white),
              label: "General",
            ),
          ],
        ),
      ),
    );
  }
}
