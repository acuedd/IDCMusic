import 'dart:io';

import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/dialog_presentation.dart';
import 'package:church_of_christ/ui/widgets/dialog_round.dart';
import 'package:church_of_christ/ui/widgets/header_text.dart';
import 'package:church_of_christ/ui/widgets/list_cell.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutScreen extends StatefulWidget{
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();  
}

class _AboutScreenState extends State<AboutScreen>{
  PackageInfo _packageInfo = PackageInfo( 
    version: "Unknown",
    buildNumber: "Unknown", appName: '', packageName: '',
  );

  @override
  void initState() {
    super.initState();
    _initPackageInfo();
  }

  Future<void> _initPackageInfo() async {
    final PackageInfo info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() => _packageInfo = info);
  }
  

  Future<void> _openUrl(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {    
    return Scaffold( 
      body: SafeArea( 
        child: Column( 
          children: <Widget>[
            AppBarCarrousel(title: "Información"),
            Expanded( 
              child: ListView( children: <Widget>[
                HeaderText(text: "Sobre la app"), 
                ListCell.icon( 
                  context: context,
                  icon: Icons.info,
                  trailing: Icon(Icons.chevron_right),
                  title: "Versión ${_packageInfo.version}",
                  subtitle: "Echa un vistazo a los nuevos cambios",
                  onTap: () => Navigator.of(context).pushNamed("/changelog"),
                ), 
                const Divider(indent: 72, height: 1),
                  ListCell.icon(
                    context: context,
                    icon: Icons.copyright,
                    trailing: Icon(Icons.chevron_right),
                    title: "Disclaimer",
                    subtitle: "Importante sobre la música",
                    onTap: () => showDialog(
                      context: context,
                      builder: (context) => RoundDialog(
                        title: "DISCLAIMER",
                        children: [
                          Padding(padding: EdgeInsets.only(left: 25, right: 25),
                            child: Text(Url.disclaimer, 
                            textAlign: TextAlign.justify,
                            style: GetTextStyle.subtitle1(context)),
                          ),
                        ],
                      ),
                    ),
                  ),                  
                const Divider(indent: 72, height: 1),
                ListCell.icon( 
                  context: context,
                  icon: Icons.star,
                  trailing: Icon(Icons.chevron_right),
                  title: "¿Disfrutando de la app?",
                  subtitle: "Deja tu experiencia de tienda",
                  onTap: () async =>{
                    await InAppReview.instance.openStoreListing(
                      appStoreId: Url.appStoreID),
                  },
                ),
                HeaderText(text: "Autor"),
                ListCell.icon(
                  context: context,
                    icon: Icons.person,
                    trailing: Icon(Icons.chevron_right),
                    title: "Aplicaciones libres",
                    subtitle: "Bien diseñadas y hechas con amor",
                    onTap: () async => {
                      if(Platform.isAndroid){
                        await _openUrl(Url.authorStore),
                      }
                      else{
                        await _openUrl(Url.authorAppStore),
                      }
                    }
                  ),
                  ListCell.icon(
                    context: context,
                    icon: Icons.chat,
                    trailing: Icon(Icons.chevron_right),
                    title: "Platiquemos del app",
                    subtitle: "Agrégate al grupo en Telegram",
                    onTap: () => showDialog(
                      context: context,
                      builder: (context) => PresentationDialog.about(context, ()async{
                        Navigator.pop(context, true);
                        await _openUrl(Url.apiTelegramGroup);
                      },
                      "Contáctame"
                      ),
                    ),
                  ),
                  const Divider(indent: 72, height: 1),
                  ListCell.icon(
                    context: context,
                    icon: Icons.camera_alt,
                    trailing: Icon(Icons.chevron_right),
                    title: "Conóceme",
                    subtitle: "Contácta al autor",
                    onTap: () async {
                      await _openUrl(Url.apiInstagram);                    
                    },
                  ),
                  HeaderText(text: "Agradecimientos"),
                  ListCell.icon(
                    context: context,
                    icon: Icons.home_filled,
                    trailing: Icon(Icons.chevron_right),
                    title: "Iglesia de Cristo GT",
                    subtitle: "Iglesia de Cristo en Mixco Nueva Jerusalén",
                    onTap: () => showDialog(
                      context: context,
                      builder: (context) => RoundDialog(
                        title: "Agradecimiento",
                        children: [
                          Padding(padding: EdgeInsets.only(left: 25, right: 25),
                            child: Text(Url.strAcknoledgementChurch, 
                            textAlign: TextAlign.justify,
                            style: GetTextStyle.subtitle1(context)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(indent: 72, height: 1),
                  ListCell.icon(
                    context: context,
                    icon: Icons.favorite,
                    trailing: Icon(Icons.chevron_right),
                    title: "Gratitud",
                    subtitle: "A personas especiales",
                    onTap: () => showDialog(
                      context: context,
                      builder: (context) => RoundDialog(
                        title: "Con gratitud",
                        children: [
                          Padding(padding: EdgeInsets.only(left: 25, right: 25),
                            child: Text(Url.strAcknoledgement, 
                            textAlign: TextAlign.justify,
                            style: GetTextStyle.subtitle1(context)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(indent: 72, height: 1),
                  ListCell.icon(
                    context: context,
                    icon: Icons.thumb_up,
                    trailing: Icon(Icons.chevron_right),
                    title: "Gracias",
                    subtitle: "A todos los artistas",
                    onTap: () => showDialog(
                      context: context,
                      builder: (context) => RoundDialog(
                        title: "GRACIAS",
                        children: [
                          Padding(padding: EdgeInsets.only(left: 25, right: 25),
                            child: Text(Url.thanksToArtist, 
                            textAlign: TextAlign.justify,
                            style: GetTextStyle.subtitle1(context)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(5, 30, 5, 20),
                    child: Center(
                      child: Text(
                        "Hecho con ♥ por Ed Acu 👽",
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
              ]),
            ),            
          ],
        ),
      ),
    );
  }
}