import 'dart:async';

import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/favorite_model.dart';
import 'package:church_of_christ/provider/provider_widget.dart';
import 'package:church_of_christ/ui/page/library/library_page.dart';
import 'package:church_of_christ/ui/page/tab/favorite_page.dart';
import 'package:church_of_christ/ui/page/tab/home_page.dart';
import 'package:church_of_christ/ui/page/tab/playlists_page.dart';
import 'package:church_of_christ/ui/page/tab/settings_page.dart';
import 'package:flutter/cupertino.dart';
import 'package:church_of_christ/utils/palette.dart';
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
  StreamSubscription<String>? _noticeSub;

  @override
  void initState() {
    super.initState();
    // Avisos del reproductor (pista rota saltada, temporizador) como snackbar
    // en la raíz, visibles desde cualquier pestaña.
    _noticeSub = context.read<SongModel>().notices.listen((msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 4)));
    });
  }

  @override
  void dispose() {
    _noticeSub?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  final List<Widget> pages = const <Widget>[
    HomePage(),
    LibraryPage(showBack: false),
    FavoritePage(),
    PlaylistsPage(),
    SettingsPage(),
  ];

  @override
  Widget build(BuildContext context) {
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
        padding: const EdgeInsets.only(top: 6.0, bottom: 2.0),
        decoration: BoxDecoration(
          color: AppPalette.isDark(context) ? AppPalette.nav : AppPalette.surfaceLight,
          border: Border(top: BorderSide(color: AppPalette.isDark(context) ? AppPalette.divider : AppPalette.dividerLight)),
        ),
        child: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: _selectedIndex,
          backgroundColor: Colors.transparent,
          elevation: 0,
          selectedItemColor: AppPalette.isDark(context) ? AppPalette.text : Theme.of(context).colorScheme.secondary,
          unselectedItemColor: AppPalette.isDark(context) ? AppPalette.muted : AppPalette.mutedOf(context),
          selectedFontSize: 12,
          unselectedFontSize: 12,
          onTap: (int index){
            _pageController.jumpToPage(index);
          },
          items: <BottomNavigationBarItem>[
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined, size: 25.0),
              activeIcon: _Pill(Icons.home),
              label: "Inicio",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.library_music_outlined, size: 25.0),
              activeIcon: _Pill(Icons.library_music),
              label: "Biblioteca",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.favorite, size: 25.0),
              activeIcon: _Pill(Icons.favorite),
              label: "Favoritas",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.queue_music, size: 25.0),
              activeIcon: _Pill(Icons.queue_music),
              label: "Listas",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.settings, size: 25.0),
              activeIcon: _Pill(Icons.settings),
              label: "General",
            ),
          ],
        ),
      ),
    );
  }
}

/// Icono activo con "píldora" de acento, como en el mockup.
class _Pill extends StatelessWidget {
  final IconData icon;
  const _Pill(this.icon);

  @override
  Widget build(BuildContext context) {
    final dark = AppPalette.isDark(context);
    return Container(
      width: 56,
      height: 30,
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: dark ? AppPalette.accent.withAlpha(115) : Theme.of(context).colorScheme.secondary.withAlpha(36),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Icon(icon, size: 22, color: dark ? AppPalette.text : Theme.of(context).colorScheme.secondary),
    );
  }
}
