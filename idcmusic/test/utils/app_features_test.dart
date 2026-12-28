import 'dart:io';

import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/downloads_flag.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('en web ninguna capacidad del dispositivo está disponible', () {
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);

    final features = {
      'downloads': AppFeatures.downloads,
      'localSongs': AppFeatures.localSongs,
      'backup': AppFeatures.backup,
      'storyShare': AppFeatures.storyShare,
      'equalizer': AppFeatures.equalizer,
      'support': AppFeatures.support,
      'inAppUpdate': AppFeatures.inAppUpdate,
      'storeReview': AppFeatures.storeReview,
      'dailyNotification': AppFeatures.dailyNotification,
      'homeWidget': AppFeatures.homeWidget,
      'rehearsal': AppFeatures.rehearsal,
    };
    expect(features.entries.where((e) => e.value).map((e) => e.key), isEmpty);
    expect(features, hasLength(11));
    expect(kDownloadsEnabled, isFalse);
  });

  test('fuera de web cada capacidad conserva su regla', () {
    expect(AppFeatures.backup, isTrue);
    expect(AppFeatures.storyShare, isTrue);
    expect(AppFeatures.support, isTrue);
    expect(AppFeatures.storeReview, isTrue);
    expect(AppFeatures.dailyNotification, isTrue);
    expect(AppFeatures.localSongs, isTrue);
    expect(AppFeatures.rehearsal, isTrue);
    expect(AppFeatures.equalizer, Platform.isAndroid);
    expect(AppFeatures.inAppUpdate, Platform.isAndroid);
    expect(AppFeatures.homeWidget, Platform.isAndroid);
    expect(AppFeatures.downloads, !Platform.isIOS);
    expect(kDownloadsEnabled, AppFeatures.downloads);
  });
}
