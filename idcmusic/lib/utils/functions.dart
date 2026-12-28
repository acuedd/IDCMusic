import 'package:cached_network_image/cached_network_image.dart';
import 'package:cached_network_image_platform_interface/cached_network_image_platform_interface.dart'
    show ImageRenderMethodForWeb;
import 'package:church_of_christ/config/routes.dart';
import 'package:church_of_christ/model/name_cleaner.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/loader.dart';
import 'package:church_of_christ/utils/share_image.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/utils/app_share.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import "dart:math";
import 'dart:io';


Widget loadingIndicator() => Loader();

void goToIndex(BuildContext context){
  Navigator.of(context).pushReplacementNamed(RouteName.afterFistLayout);
}

enum Themes { light, dark, black, monokai, system }

class Utils {
  static Color convertIntColor(String color) {
    return Color(int.parse(color.replaceAll('#', ''), radix: 16))
        .withValues(alpha: 1.0);
  }

  /// Píxeles físicos para decodificar una portada que ocupa [logicalWidth]
  /// puntos lógicos. El tope es el del nivel de rendimiento, 1440 px como
  /// mucho: más no se ve y sí pesa en memoria.
  static int coverCachePx(BuildContext context, double logicalWidth, {int? max}) =>
      (logicalWidth * MediaQuery.devicePixelRatioOf(context))
          .round()
          .clamp(1, max ?? context.read<PerformanceModel?>()?.profile.coverMaxPx ?? 1440);

  /// Proveedor de una portada remota. En web se descarga y se identifica por
  /// su contenido: el servidor entrega JPEG con tipo `image/png` y el motor
  /// web, que se fía de esa cabecera, no los decodifica desde la URL.
  static CachedNetworkImageProvider coverProvider(String url) =>
      CachedNetworkImageProvider(url, imageRenderMethodForWeb: ImageRenderMethodForWeb.HttpGet);

  /// Con [cacheWidth] (px físicos) la imagen remota se decodifica a ese tamaño
  /// en vez de a resolución completa, sin deformarla si no es cuadrada.
  static image(String? src, {height, width, fit, justprovide, int? cacheWidth, int? cacheHeight}) {
    try{
      if(src != null && src != '') {
        if (src.startsWith('http')) {
          if(justprovide == true){
            return coverProvider(src);
          }
          else{
            final ImageProvider provider = coverProvider(src);
            return Image(
              image: cacheWidth == null
                  ? provider
                  : ResizeImage(provider,
                      width: cacheWidth, height: cacheHeight, policy: ResizeImagePolicy.fit),
              height: height,
              width: width,
              fit: fit,
              errorBuilder: (_, __, ___) => Image.asset('assets/icons/acamusic.png',
                  height: height, width: width, fit: fit));
          }          
        }
        else{
          return Image.asset(src, height: height, width: width, fit: fit);
        }
      }else{
        return Image.asset('assets/icons/acamusic.png');
      }

    }catch(e){
      return Image.asset('assets/icons/acamusic.png');
    }
  }

  static String wrapAssets(String url) {
    return "assets/images/" + url;
  }

  static Widget placeHolder({double? width, double? height}) {
    return SizedBox(
        width: width,
        height: height,
        child: CupertinoActivityIndicator(radius: min(10.0, (width ?? 30.0) / 3)));
  }

  static Widget error({double? width, double? height, double? size}) {
    return SizedBox(
        width: width,
        height: height,
        child: Icon(
          Icons.error_outline,
          size: size,
        ));
  }


  /// Comparte la canción con su enlace directo; quien tenga la app la abre
  /// en el reproductor y quien no, llega a la tienda desde la web.
  static Future<void> share(Song s) async {
    await AppShare.share(ShareParams(subject: 'Acaplayer', text: songShareText(s)));
  }

  /// Texto con que se comparte una canción: su enlace y la tienda, o solo
  /// la tienda si no tiene id.
  static String songShareText(Song s) {
    final store = (AppPlatform.isIOS) ? Url.appStore : Url.playStore;
    final link = DeepLinks.shareUri(s);
    return link == null
        ? 'Escucha *${s.title}* de ${s.author} en ${Url.appName}\n$store'
        : 'Escucha *${s.title}* de ${s.author} en ${Url.appName}\n$link\n\n¿No tienes la app? $store';
  }

  /// Comparte un texto ya armado (p. ej. el mensaje del día con su canción).
  static Future<void> shareText(String text) =>
      AppShare.share(ShareParams(subject: 'Acaplayer', text: text));

  /// Comparte [text] con la imagen de [imageUrl] adjunta (p. ej. la portada
  /// del disco del mensaje del día). Toma la imagen de la misma caché que
  /// usan las portadas; si no hay URL, no llega en [timeout] o falla, se
  /// comparte solo el texto.
  static Future<void> shareTextWithImage(String text, String? imageUrl,
      {Duration timeout = const Duration(seconds: 6)}) async {
    final url = imageUrl ?? '';
    // En web la portada no es un archivo que se pueda adjuntar.
    if (url.isEmpty || AppPlatform.isWeb) return shareText(text);
    File? file;
    try {
      file = await DefaultCacheManager().getSingleFile(url).timeout(timeout);
    } catch (_) {
      file = null;
    }
    if (file == null || !await file.exists()) return shareText(text);
    await AppShare.share(ShareParams(
      subject: 'Acaplayer',
      text: text,
      files: [XFile(file.path, mimeType: imageMimeFor(file.path))],
    ));
  }

  /// Comparte una lista con su enlace; quien tenga la app la importa con un
  /// toque. Devuelve false si la lista no se puede compartir por enlace
  /// (vacía o con más de [DeepLinks.maxPlaylistIds] canciones).
  static Future<bool> sharePlaylist(Playlist p) async {
    final link = DeepLinks.playlistShareUri(p);
    if (link == null) return false;
    final store = (AppPlatform.isIOS) ? Url.appStore : Url.playStore;
    final n = p.songs.length;
    final text = 'Escucha mi lista *${p.name}* ($n ${n == 1 ? 'canción' : 'canciones'}) '
        'en ${Url.appName}\n$link\n\n¿No tienes la app? $store';
    await AppShare.share(ShareParams(subject: 'Acaplayer', text: text));
    return true;
  }

  static List shuffle(List items) {
    var random = Random();

    // Go through all elements.
    for (var i = items.length - 1; i > 0; i--) {

      // Pick a pseudorandom number according to the list length
      var n = random.nextInt(i + 1);

      var temp = items[i];
      items[i] = items[n];
      items[n] = temp;
    }

    return items;
  }
}

class GetTextStyle{
  static SS( BuildContext context){
    return TextStyle(
      fontSize: 10, 
      color: Colors.grey,
      fontWeight: FontWeight.w700,
    );    
  }

  static S( BuildContext context){
    return TextStyle(
      fontSize: 11, 
      color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.5),
      fontWeight: FontWeight.w700,
    );    
  }

  static SM( BuildContext context){
    return TextStyle(
      fontSize: 12, 
      //color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.5),
      fontWeight: FontWeight.w600,
    );    
  }

  static M(BuildContext context){
    return TextStyle(
      fontSize: 14, 
      //color: Theme.of(context).textTheme.,
      fontWeight: FontWeight.w700,
    );    
  }

  static L(BuildContext context){
    return TextStyle(
      fontSize: 18, 
      //color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.5),
      fontWeight: FontWeight.w700,
    );    
  }

  static XL(BuildContext context){
    return TextStyle(
      fontSize: 22,     
      fontWeight: FontWeight.bold,
      letterSpacing: 1.2,
    );    
  }

  static LXL(BuildContext context, {color}){
    if(color != null){
      return TextStyle(
        fontSize: 25,     
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
        color: color
      );    
    }
    else{
      return TextStyle(
        fontSize: 25,     
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
      );    
    }    
  }

  static XXL(BuildContext context, {color}){
    if(color != null){
      return TextStyle(
      fontSize: 38,     
      fontWeight: FontWeight.bold,
      letterSpacing: 1.2,
      color:color,
    );    
    }
    else{
      return TextStyle(
      fontSize: 38,     
      fontWeight: FontWeight.bold,
      letterSpacing: 1.2,
    );    
    }    
  }
 
  static TITLE(BuildContext context){
    return TextStyle(
      fontSize: 50, 
      fontWeight: FontWeight.w300,
      height: 2.0,
    );
  }

  static subtitle1(BuildContext context){
    return Theme.of(context).textTheme.titleMedium?.copyWith(
      color: Theme.of(context).textTheme.bodySmall?.color,
    );
  }

  static headline6(BuildContext context){
    return Theme.of(context).textTheme.titleLarge?.copyWith(
      color: Theme.of(context).textTheme.bodySmall?.color,
    );
  }

  static APPBAR(BuildContext context){
    return TextStyle(
      fontSize: 22,     
      fontWeight: FontWeight.bold,
      letterSpacing: 1.2,
      color: Colors.black,
    );    
  } 
}

class IconFonts {
  IconFonts._();

  /// iconfont:flutter base
  static const String fontFamily = 'iconfont';

  static const pageEmpty = Icons.error_outline; //IconData(0xe63c, fontFamily: fontFamily);
  static const pageError = Icons.phonelink_erase_rounded; //IconData(0xe600, fontFamily: fontFamily);
  static const pageNetworkError = Icons.perm_scan_wifi;//IconData(0xe65f, fontFamily: fontFamily);
  static const pageUnAuth = Icons.person_add_disabled;//IconData(0xe65f, fontFamily: fontFamily);
}

List<Song>  convertResponseToListSong(dynamic data){
    List<Song> response = [];

    for(var i = 0; i<data.length; i++){    
      Map<dynamic,dynamic> mySong = <dynamic,dynamic>{};
      mySong["type"] = "netease";      
      mySong["songid"] = data[i]["id_resource"];
      mySong["title"] = cleanName(data[i]["title_resource"]?.toString());
      mySong["author"] = cleanName(data[i]["fullname"]?.toString());
      mySong["lrc"] = data[i]["duration"];
      final String strUrl = "${data[i]["path"]}";
      final String strImagePath = "${data[i]["path_image"]}";

      if (strUrl.startsWith('http')) {
        mySong["link"] = "${data[i]["path"]}";
        mySong["url"] = "${data[i]["path"]}";
      }
      else{
        mySong["url"] = "${Url.getURL()}/${data[i]["path"]}";
        mySong["link"] = "${Url.getURL()}/${data[i]["path"]}";
      }

      // Sin imagen no se arma una URL al directorio raíz (devolvía HTML).
      mySong["pic"] = Url.media(data[i]["path_image"]);
                  
      mySong["sourcetype"] = data[i]["sourcetype"];
      mySong["name_collection"] = cleanName(data[i]["name_collection"]?.toString());
      mySong["id_collection"] = data[i]["id_collection"];
      mySong["choral"] = data[i]["choral"];
      mySong["ext"] = data[i]["ext"];
      mySong["tags"] = data[i]["tags"];
      mySong["enabledownload"] = data[i]["specialaccess"];
      mySong["specialaccess"] = data[i]["specialaccess"];
      mySong["has_annotation1"] = data[i]["has_annotation1"];
      mySong["has_annotation2"] = data[i]["has_annotation2"];
      response.add(Song.fromJsonMap(mySong));
    }

    return response;
  }

  class AntDesign {
  static const IconData stepforward = IconData(58880,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData stepbackward = IconData(58881,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData forward = IconData(58882,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData banckward = IconData(58883,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData caretright = IconData(58884,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData caretleft = IconData(58885,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData caretdown = IconData(58886,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData caretup = IconData(58887,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData rightcircle = IconData(58888,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData leftcircle = IconData(58889,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData upcircle = IconData(58890,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData downcircle = IconData(58891,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData rightcircleo = IconData(58892,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData leftcircleo = IconData(58893,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData upcircleo = IconData(58894,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData downcircleo = IconData(58895,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData verticleleft = IconData(58896,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData verticleright = IconData(58897,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData back = IconData(58898,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData retweet = IconData(58899,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData shrink = IconData(58900,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData arrowsalt = IconData(58901,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData doubleright = IconData(58903,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData doubleleft = IconData(58904,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData arrowdown = IconData(58905,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData arrowup = IconData(58906,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData arrowright = IconData(58907,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData arrowleft = IconData(58908,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData down = IconData(58909,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData up = IconData(58910,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData right = IconData(58911,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData left = IconData(58912,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData minussquareo = IconData(58913,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData minuscircle = IconData(58914,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData minuscircleo = IconData(58915,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData minus = IconData(58916,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData pluscircleo = IconData(58917,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData pluscircle = IconData(58918,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData plus = IconData(58919,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData infocirlce = IconData(58920,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData infocirlceo = IconData(58921,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData info = IconData(58922,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData exclamation = IconData(58923,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData exclamationcircle = IconData(58924,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData exclamationcircleo = IconData(58925,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData closecircle = IconData(58926,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData closecircleo = IconData(58927,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData checkcircle = IconData(58928,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData checkcircleo = IconData(58929,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData check = IconData(58930,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData close = IconData(58931,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData customerservice = IconData(58932,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData creditcard = IconData(58933,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData codesquareo = IconData(58934,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData book = IconData(58935,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData barschart = IconData(58936,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData bars = IconData(58937,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData question = IconData(58938,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData questioncircle = IconData(58939,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData questioncircleo = IconData(58940,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData pause = IconData(58941,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData pausecircle = IconData(58942,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData pausecircleo = IconData(58943,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData clockcircle = IconData(58944,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData clockcircleo = IconData(58945,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData swap = IconData(58946,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData swapleft = IconData(58947,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData swapright = IconData(58948,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData plussquareo = IconData(58949,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData frown = IconData(58950,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData menufold = IconData(58968,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData mail = IconData(58969,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData link = IconData(58971,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData areachart = IconData(58972,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData linechart = IconData(58973,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData home = IconData(58974,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData laptop = IconData(58975,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData star = IconData(58976,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData staro = IconData(58977,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData filter = IconData(58979,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData meho = IconData(58982,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData meh = IconData(58983,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData shoppingcart = IconData(58984,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData save = IconData(58985,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData user = IconData(58986,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData videocamera = IconData(58987,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData totop = IconData(58988,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData team = IconData(58989,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData sharealt = IconData(58993,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData setting = Icons.settings;
  static const IconData picture = IconData(58996,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData phone = IconData(58997,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData paperclip = IconData(58998,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData notification = Icons.notifications;
  static const IconData menuunfold = IconData(59001,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData inbox = IconData(59002,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData lock = IconData(59003,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData qrcode = IconData(59004,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData tags = IconData(59005,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData tagso = IconData(59006,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData cloudo = IconData(59007,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData cloud = IconData(59008,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData cloudupload = IconData(59009,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData clouddownload = IconData(59010,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData clouddownloado = IconData(59011,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData clouduploado = IconData(59012,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData enviroment = IconData(59013,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData enviromento = IconData(59014,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData eye = IconData(59015,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData eyeo = IconData(59016,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData camera = IconData(59017,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData camerao = IconData(59018,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData windows = IconData(59019,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData export2 = IconData(59024,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData export = IconData(59025,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData circledowno = IconData(59027,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData circledown = IconData(59028,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData hdd = IconData(59034,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData ie = IconData(59035,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData delete = IconData(59039,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData enter = IconData(59040,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData pushpino = IconData(59041,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData pushpin = IconData(59042,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData heart = IconData(59043,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData hearto = IconData(59044,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData smile_circle = IconData(59047,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData smileo = IconData(59048,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData frowno = IconData(59049,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData calculator = IconData(59050,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData chrome = IconData(59052,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData github = IconData(59053,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData iconfontdesktop = IconData(59060,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData caretcircleoup = IconData(59061,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData upload = IconData(59062,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData download = IconData(59063,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData piechart = IconData(59064,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData lock1 = IconData(59065,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData unlock = IconData(59066,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData windowso = IconData(59068,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData dotchart = IconData(59069,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData barchart = IconData(59070,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData codesquare = IconData(59071,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData plussquare = IconData(59072,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData minussquare = IconData(59073,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData closesquare = IconData(59074,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData closesquareo = IconData(59075,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData checksquare = IconData(59076,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData checksquareo = IconData(59077,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData fastbackward = IconData(59078,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData fastforward = IconData(59079,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData upsquare = IconData(59080,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData downsquare = IconData(59081,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData leftsquare = IconData(59082,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData rightsquare = IconData(59083,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData rightsquareo = IconData(59084,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData leftsquareo = IconData(59085,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData down_square_o = IconData(59086,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData up_square_o = IconData(59087,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData play = IconData(59088,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData playcircleo = IconData(59089,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData tag = IconData(59090,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData tago = IconData(59091,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData addfile = IconData(59664,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData folder1 = IconData(58978,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData file1 = IconData(58980,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData switcher = IconData(59667,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData addfolder = IconData(59668,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData folderopen = IconData(59033,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData search1 = IconData(58992,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData ellipsis1 = IconData(58951,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData calendar = IconData(59067,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData filetext1 = IconData(59032,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData copy1 = IconData(58952,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData jpgfile1 = IconData(59036,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData pdffile1 = IconData(59059,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData exclefile1 = IconData(59056,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData pptfile1 = IconData(59057,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData unknowfile1 = IconData(59055,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData wordfile1 = IconData(59058,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData dingding = IconData(59683,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData dingding_o = IconData(59685,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData mobile1 = IconData(59000,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData tablet1 = IconData(58990,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData bells = IconData(58958,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData disconnect = IconData(58959,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData database = IconData(58960,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData barcode = IconData(58962,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData hourglass = IconData(58963,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData key = IconData(58964,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData flag = IconData(58965,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData layout = IconData(58966,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData printer = IconData(58995,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData USB = IconData(59095,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData skin = IconData(59096,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData tool = IconData(59097,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData car = IconData(59100,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData addusergroup = IconData(59101,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData carryout = IconData(59103,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData deleteuser = IconData(59104,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData deleteusergroup = IconData(59105,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData man = IconData(59106,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData isv = IconData(59107,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData gift = IconData(59108,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData idcard = IconData(59109,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData medicinebox = IconData(59110,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData redenvelopes = IconData(59111,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData rest = IconData(59112,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData Safety = IconData(59114,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData wallet = IconData(59115,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData woman = IconData(59116,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData adduser = IconData(59117,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData bank = IconData(59118,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData Trophy = IconData(59119,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData loading1 = IconData(59054,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData loading2 = IconData(58957,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData like2 = IconData(59037,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData dislike2 = IconData(59038,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData like1 = IconData(58956,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData dislike1 = IconData(58955,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData bulb1 = IconData(58953,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData rocket1 = IconData(59663,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData select1 = IconData(58954,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData apple1 = IconData(59020,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData apple_o = IconData(59092,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData android1 = IconData(59704,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData android = IconData(59021,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData aliwangwang_o1 = IconData(59023,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData aliwangwang = IconData(59022,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData pay_circle1 = IconData(59045,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData pay_circle_o1 = IconData(59046,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData poweroff = IconData(59093,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData trademark = IconData(58961,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData find = IconData(59099,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData copyright = Icons.copyright;
  static const IconData sound = IconData(59113,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData earth = IconData(59121,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData wifi = IconData(59094,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData sync_icon = IconData(59098,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData reload1 = IconData(58902,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData message1 = IconData(59051,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData shake = IconData(59727,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData API = IconData(59729,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData appstore_o = IconData(59029,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData appstore1 = IconData(59030,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData scan1 = IconData(59031,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData exception1 = IconData(58981,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData contacts = IconData(59120,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData solution1 = IconData(58991,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData fork = IconData(59122,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData edit = IconData(59026,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData form = IconData(59798,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData warning = IconData(59799,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData table = IconData(59800,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData dashboard = IconData(59802,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData indent_left = IconData(59814,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData indent_right = IconData(59815,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData menu_unfold = IconData(59820,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData menu_fold = IconData(59821,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData antdesign = IconData(59826,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData alipay_square = IconData(59827,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData codepen_circle = IconData(59828,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData google = IconData(59829,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData amazon = IconData(59830,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData codepen = IconData(59831,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData facebook_square = IconData(59832,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData dropbox = IconData(59833,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData googleplus = IconData(59834,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData linkedin_square = IconData(59835,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData medium_monogram = IconData(59836,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData gitlab = IconData(59837,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData medium_wordmark = IconData(59838,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData QQ = IconData(59839,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData skype = IconData(59840,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData taobao_square = IconData(59841,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData alipay_circle = IconData(59842,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData youtube = IconData(59843,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData wechat = IconData(59844,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData twitter = IconData(59845,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData weibo = IconData(59846,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData HTML = IconData(59847,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData taobao_circle = IconData(59123,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData weibo_circle = IconData(59124,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData weibo_square = IconData(59125,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData CodeSandbox = IconData(59860,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData aliyun = IconData(59892,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData zhihu = IconData(59139,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData behance = IconData(59143,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData dribbble = IconData(59145,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData dribbble_square = IconData(59146,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData behance_square = IconData(59144,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData file_markdown = IconData(59140,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData instagram = Icons.camera_alt_outlined;
  static const IconData yuque = IconData(59148,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
  static const IconData slack = Icons.forum;
  static const IconData slack_square = IconData(59142,
      fontFamily: "AntDesign", fontPackage: "flutter_vector_icons");
}