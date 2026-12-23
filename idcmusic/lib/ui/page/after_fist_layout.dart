


import 'package:church_of_christ/config/routes.dart';
import 'package:church_of_christ/ui/page/welcome_page.dart';
import 'package:church_of_christ/ui/widgets/loader.dart';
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
    return new Scaffold(  
      body: new Center(  
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Center(child: Text("Cargando..."),),
            Loader(),
        ]),
      ),  
    );  
  }

}