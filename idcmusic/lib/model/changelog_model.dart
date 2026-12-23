import 'package:church_of_christ/provider/view_state_list_model.dart';
import 'package:church_of_christ/service/changelog_source.dart';

/// Novedades de la app, leídas del CHANGELOG.md empaquetado.
class ChangelogModel extends ViewStateListModel {
  ChangelogModel();

  @override
  Future<Map<dynamic, dynamic>> loadData() async {
    final data = await ChangelogSource.load();
    return data.isEmpty ? {} : {"valido": 1, "data": data};
  }

  @override
  Future<dynamic> refresh({bool init = false}) async {
    try {
      final data = await loadData();
      list.clear();
      if (data.isEmpty) {
        setEmpty();
      } else {
        onCompleted(data);
        list = data;
        setIdle();
      }
      return data;
    } catch (e, s) {
      if (init) list.clear();
      setError(e, s);
      return null;
    }
  }
}
