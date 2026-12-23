import 'package:church_of_christ/model/artist_model.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/provider/view_state_refresh_list_model.dart';
import 'package:church_of_christ/service/base_repository.dart';
import 'package:church_of_christ/utils/functions.dart';

class HomeModel extends ViewStateRefreshListModel {
  static const albumValueList = [':(', '(TT_TT)', '(TT_TT)', '(TT_TT)', '(TT_TT)'];

  CollectionModel _albums = CollectionModel(collections: []);
  CollectionModel _albums2 = CollectionModel(collections: []);
  AuthorModel _authors = AuthorModel(authors: []);
  List<Song> _forYou = [];
  List<Song> _songsRecently = [];
  List<Song> _dailyMix0 = [];
  List<Song> _dailyMix1 = [];
  List<Song> _dailyMix2 = [];

  CollectionModel get albums => _albums;
  CollectionModel get albums2 => _albums2;
  AuthorModel get authors => _authors;
  List<Song> get forYou => _forYou;
  List<Song> get songsRecently => _songsRecently;
  List<Song> get dailyMix0 => _dailyMix0;
  List<Song> get dailyMix1 => _dailyMix1;
  List<Song> get dailyMix2 => _dailyMix2;

  @override
  Future<Map<dynamic, dynamic>> loadData({int? pageNum}) async {
    final result = await Future.wait<dynamic>([
      BaseRepository.fetchCollections(randomSort: "true", limitFrom: "0", limitTo: "7"),
      BaseRepository.fetchShongList(randomSort: "true", limitFrom: "0", limitTo: "10"),
      BaseRepository.fetchShongList(randomSort: "true", recently: "Y"),
      BaseRepository.fetchCollections(randomSort: "true", limitFrom: "0", limitTo: "7"),
      BaseRepository.fetchAuthors(randomSort: "true", limitFrom: "0", limitTo: "7"),
      BaseRepository.fetchShongList(randomSort: "true", limitFrom: "0", limitTo: "25"),
      BaseRepository.fetchShongList(randomSort: "true", limitFrom: "0", limitTo: "50"),
      BaseRepository.fetchShongList(randomSort: "true", limitFrom: "0", limitTo: "100"),
    ]);

    Map<dynamic, dynamic> asMap(dynamic v) => v is Map ? v : <dynamic, dynamic>{};
    List<Song> songsOf(dynamic v) {
      final m = asMap(v);
      return m.containsKey("resources") ? convertResponseToListSong(m["resources"] ?? []) : [];
    }

    _albums = CollectionModel.fromJson(asMap(result[0]));
    _albums2 = CollectionModel.fromJson(asMap(result[3]));
    _authors = AuthorModel.fromJson(asMap(result[4]));
    _forYou = songsOf(result[1]);
    _songsRecently = songsOf(result[2]);
    _dailyMix0 = songsOf(result[5]);
    _dailyMix1 = songsOf(result[6]);
    _dailyMix2 = songsOf(result[7]);

    return asMap(result[2]);
  }
}
