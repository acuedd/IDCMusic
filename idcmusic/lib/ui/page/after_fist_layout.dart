


import 'package:church_of_christ/config/routes.dart';
import 'package:church_of_christ/ui/page/welcome_page.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AfterFist extends StatefulWidget{
  const AfterFist({super.key});

  @override
  State<AfterFist> createState() => _AfterFist();
}

class _AfterFist extends State<AfterFist> {

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => checkFirstSeen());
  }


  Future checkFirstSeen() async {  
    SharedPreferences prefs = await SharedPreferences.getInstance();  
    if (!mounted) return;
    bool seen = (prefs.getBool('seen') ?? false);  
    if (seen) {  
      Navigator.of(context).pushReplacementNamed(RouteName.tab);
    } else {  
      await prefs.setBool('seen', true);  
      Navigator.of(context).pushReplacement(  
        MaterialPageRoute(builder: (context) => const WelcomeScreen()));  
    }  
  }  

  @override
  Widget build(BuildContext context) {
    // Puente de unos milisegundos entre el splash nativo y las pestañas:
    // mismo fondo y logo para que no haya "salto" ni texto de carga.
    return Scaffold(
      backgroundColor: AppPalette.isDark(context) ? AppPalette.bg : Theme.of(context).scaffoldBackgroundColor,
      body: Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Image.asset('assets/icons/acamusic.png', width: 120, height: 120),
        ),
      ),
    );
  }
}
