part of 'song_model.dart';

class Song {
  String? type;
  String? link;
  dynamic songid;
  String? title;
  String? author;
  String? lrc;
  String? url;
  String? pic;
  String? ext;
  String? annotation1;
  String? annotation2;

  // ignore: non_constant_identifier_names
  dynamic name_collection;

  /// Id del álbum en el catálogo (`id_collection`); null en cachés viejas.
  dynamic idCollection;

  /// Clasificación Vox Estudio guardada (`choral` en la caché); null si la
  /// pista viene de una caché vieja o del API y hay que leer el título.
  bool? choralHint;
  dynamic sourcetype;
  List<Tag> tags;

  Song({
    this.type,
    this.link,
    this.songid,
    this.title,
    this.author,
    this.lrc,
    this.url,
    this.pic,
    this.ext,
    this.annotation1,
    this.annotation2,
    this.name_collection,
    this.idCollection,
    this.choralHint,
    this.sourcetype,
    this.tags = const [],
  });

  Song.fromJsonMap(Map<dynamic, dynamic> map)
      : type = map["type"]?.toString(),
        link = map["link"]?.toString(),
        songid = map["songid"],
        title = map["title"]?.toString(),
        author = map["author"]?.toString(),
        lrc = map["lrc"]?.toString(),
        url = map["url"]?.toString(),
        pic = map["pic"]?.toString(),
        ext = map["ext"]?.toString(),
        annotation1 = map["has_annotation1"]?.toString(),
        annotation2 = map["has_annotation2"]?.toString(),
        name_collection = map["name_collection"],
        idCollection = map["id_collection"],
        choralHint = map["choral"] is bool ? map["choral"] as bool : null,
        sourcetype = map["sourcetype"],
        tags = (map["tags"] is List)
            ? (map["tags"] as List).whereType<Map>().map(Tag.fromJson).toList()
            : const [];

  Map<String, dynamic> toJson() => {
        'type': type,
        'link': link,
        'songid': songid,
        'title': title,
        'author': author,
        'lrc': lrc,
        'url': url,
        'pic': pic,
        'ext': ext,
        'has_annotation1': annotation1,
        'has_annotation2': annotation2,
        'name_collection': name_collection,
        'id_collection': idCollection,
        'choral': isChoralPractice,
        'sourcetype': sourcetype,
      };

  /// Dos canciones son la misma si tienen el mismo `songid`.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Song && songid != null && '${other.songid}' == '$songid');

  @override
  int get hashCode => '$songid'.hashCode;
}

class Tag {
  // ignore: non_constant_identifier_names
  dynamic id_tag;
  // ignore: non_constant_identifier_names
  dynamic name_tag;

  Tag({this.id_tag, this.name_tag});

  factory Tag.fromJson(Map<dynamic, dynamic> json) =>
      Tag(id_tag: json["id_tag"], name_tag: json["name_tag"]);
}
