import 'package:church_of_christ/provider/view_state_list_model.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String kSearchHistory = 'kSearchHistory';

class SearchHistoryModel extends ViewStateListModel<String> {
  Future<void> clearHistory() async {
    debugPrint("clearHistory");
    final sharedPreferences = await SharedPreferences.getInstance();
    await sharedPreferences.remove(kSearchHistory);
    list.clear();
    setEmpty();
  }

  Future<void> addHistory(String keyword) async {
    final sharedPreferences = await SharedPreferences.getInstance();
    final histories = sharedPreferences.getStringList(kSearchHistory) ?? [];
    histories
      ..remove(keyword)
      ..insert(0, keyword);
    await sharedPreferences.setStringList(kSearchHistory, histories.take(20).toList());
    notifyListeners();
  }

  @override
  Future<Map<dynamic, dynamic>> loadData() {
    throw UnimplementedError();
  }
}
