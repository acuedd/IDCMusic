import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';

class BaseRepository {
  
  static Future<Map<dynamic, dynamic>> fetchShongList({
    String? active, String? nameAuthor, String? nameTag, String? nameCollection,
    String? idCollection, String? titleResource, String? lessTime, String? olderTime,
    String? randomSort, String? limitTo, String? limitFrom, String? recently, String? idAuthor,
  }) async {
    final conn = Connection();

    final params = <String, dynamic>{};
    if(nameAuthor != null && nameAuthor.toString().isNotEmpty){
      params["nameAuthor"] = nameAuthor;
    }
    if(nameTag != null && nameTag.toString().isNotEmpty){
      params["nameTag"] = nameTag;
    }
    if(nameCollection != null && nameCollection.toString().isNotEmpty){
      params["nameCollection"] = nameCollection;
    }
    if(idCollection != null && idCollection.toString().isNotEmpty){
      params["idCollection"] = idCollection;
    }
    if(titleResource != null && titleResource.toString().isNotEmpty){
      params["titleResource"] = titleResource;
    }
    if(randomSort != null && randomSort.toString().isNotEmpty){
      params["random_sort"] = randomSort;
    }
    if(limitFrom != null && limitFrom.toString().isNotEmpty){
      params["limit_from"] = limitFrom;
    }
    if(limitTo != null && limitTo.toString().isNotEmpty){
      params["limit_to"] = limitTo;
    }
    if(recently == "Y"){
      params["recently"] = (recently == "Y")?"Y":"N";
    }
    if(idAuthor != null && idAuthor.toString().isNotEmpty){
      params["id_author"] = idAuthor;
    }

    params["active"] = "Y";  

    return _asMap(await conn.connect("songs", params));
  }

  static Future<Map<dynamic, dynamic>> fetchAuthors({
    String? nameAuthor, String? randomSort, String? limitTo, String? limitFrom,
  }) async {
    final conn = Connection();

    final params = <String, dynamic>{};
    if(nameAuthor != null && nameAuthor.toString().isNotEmpty){
      params["nameCollection"] = nameAuthor;
    }
    if(randomSort != null && randomSort.toString().isNotEmpty){
      params["random_sort"] = randomSort;
    }
    if(limitFrom != null && limitFrom.toString().isNotEmpty){
      params["limit_from"] = limitFrom;
    }
    if(limitTo != null && limitTo.toString().isNotEmpty){
      params["limit_to"] = limitTo;
    }

    return _asMap(await conn.connect("authors", params));
  }

  static Future<Map<dynamic, dynamic>> fetchCollections({
    String? nameAuthor, String? releaseDate, String? lowerReleaseDate, String? nameCollection,
    String? randomSort, String? limitTo, String? limitFrom,
  }) async {
    final conn = Connection();

    final params = <String, dynamic>{};

    if(nameAuthor != null && nameAuthor.toString().isNotEmpty){
      params["nameAuthor"] = nameAuthor;
    }
    if(releaseDate != null && releaseDate.toString().isNotEmpty){
      params["releaseDate"] = releaseDate;
    }
    if(lowerReleaseDate != null && lowerReleaseDate.toString().isNotEmpty){
      params["lowerReleaseDate"] = lowerReleaseDate;
    }
    if(nameCollection != null && nameCollection.toString().isNotEmpty){
      params["nameCollection"] = nameCollection;
    }
    if(randomSort != null && randomSort.toString().isNotEmpty){
      params["random_sort"] = randomSort;
    }
    if(limitFrom != null && limitFrom.toString().isNotEmpty){
      params["limit_from"] = limitFrom;
    }
    if(limitTo != null && limitTo.toString().isNotEmpty){
      params["limit_to"] = limitTo;
    }
    params["activeCollection"] = "Y";  

    return _asMap(await conn.connect("collections", params));
  }  

  static Future<Map<dynamic, dynamic>> fetchChangelog() async{
    final conn = Connection();
    final response = await conn.fetchData(Url.changelog);
    return {"valido": 1, "data": response};
  }

  static Future<Map<dynamic, dynamic>> getLastVersionApp(String os, String appname, {String? version}) async {
    final conn = Connection();
    final params = <String, dynamic>{};
    params["os"] = os;
    params["app"] = appname;
    if(version != null && version.toString().isNotEmpty){
      params["versionapp"] = version;
    }
    debugPrint("VERSIONAPP $params");
    return _asMap(await conn.connect("versionApp", params));
  }

  static Future<Map<dynamic, dynamic>> checkUpDateFavoriteList({
    String? date, String? time,
  }) async {
    final conn = Connection();
    final params = <String, dynamic>{};
    params["dateToCheck"] = date;
    params["timeToCheck"] = time;  

    return _asMap(await conn.connect("checkUpDateFavoriteList", params));

  }

  /// Pendiente de backend: todavía no existe la operación para guardar la
  /// lista de favoritas, así que solo se arma el cuerpo y se devuelve vacío.
  static Future<Map<dynamic, dynamic>> saveFavoriteList({
    List<Song> songs = const [],
  }) async {
    final data = songs.map((s) => s.toJson()).toList();
    debugPrint('saveFavoriteList: ${data.length} canciones (sin operación en el backend)');
    return {};
  }

  static Future<Map<dynamic, dynamic>> fetchAnnotations({
    String? idResource,
  }) async {
    final conn = Connection();
    final params = <String, dynamic>{};
    params["id-resource"] = idResource;

    return _asMap(await conn.connect("getAnnotations", params));
  }

  /// El servidor debe devolver un objeto JSON; cualquier otra cosa (HTML de
  /// un anti-bot, texto) se convierte en respuesta inválida con `razon`.
  static Map<dynamic, dynamic> _asMap(dynamic response) {
    if (response is Map) return response;
    return {"valido": 0, "razon": "Respuesta inesperada del servidor"};
  }
}
