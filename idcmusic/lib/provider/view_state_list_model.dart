import 'package:church_of_christ/provider/view_state_model.dart';

abstract class ViewStateListModel<T> extends ViewStateModel {
  Map<dynamic, dynamic> list = <dynamic, dynamic>{};

  Future<void> initData() async {
    setBusy();
    await refresh(init: true);
  }

  Future<dynamic> refresh({bool init = false}) async {
    try {
      final data = await loadData();
      if (data.isEmpty) {
        list.clear();
        setEmpty();
      } else {
        onCompleted(data);
        list.clear();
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

  Future<Map<dynamic, dynamic>> loadData();

  void onCompleted(Map<dynamic, dynamic> data) {}
}
