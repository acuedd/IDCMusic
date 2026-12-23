import 'package:church_of_christ/provider/view_state_refresh_list_model.dart';
import 'package:church_of_christ/service/base_repository.dart';
import 'package:church_of_christ/utils/url.dart';

class ArtistModel extends ViewStateRefreshListModel<AuthorModel> {
  final String? input;

  ArtistModel({this.input});

  @override
  Future<Map<dynamic, dynamic>> loadData({int? pageNum}) async {
    return await BaseRepository.fetchAuthors();
  }
}

class AuthorModel {
  List<Author> authors;

  AuthorModel({required this.authors});

  factory AuthorModel.fromJson(Map json) {
    final detail = json["detailAuthors"];
    return AuthorModel(
      authors: detail is List ? detail.whereType<Map>().map(Author.fromJson).toList() : [],
    );
  }

  factory AuthorModel.fromJsonCollection(Map json) {
    final res = json["resources"];
    return AuthorModel(
      authors: res is List ? res.whereType<Map>().map(Author.fromJson).toList() : [],
    );
  }
}

// ignore_for_file: non_constant_identifier_names
class Author {
  dynamic id;
  dynamic nickname;
  dynamic fullname;
  dynamic firstname;
  dynamic lastname;
  String path_image;
  dynamic biography_author;

  Author({
    this.id,
    this.nickname,
    this.fullname,
    this.firstname,
    this.lastname,
    this.path_image = '',
    this.biography_author,
  });

  factory Author.fromJson(Map<dynamic, dynamic> json) => Author(
        id: json["id"],
        nickname: json["nickname"],
        fullname: json["fullname"],
        firstname: json["firstname"],
        lastname: json["lastname"],
        path_image: Url.media(json["path_image"]),
        biography_author: json["biography_author"],
      );
}
