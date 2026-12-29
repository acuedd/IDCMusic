import 'dart:io';

import 'package:church_of_christ/service/offline_bridge.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/downloads_flag.dart';
import 'package:flutter_test/flutter_test.dart';

import '../model/download_model_web_test.dart' show FakeBridge;

void main() {
  test('en web, sin soporte del navegador, ninguna capacidad está disponible', () {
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

  test('en web las descargas siguen al soporte del navegador, y nada más', () {
    AppPlatform.debugIsWeb = true;
    final bridge = FakeBridge();
    OfflineBridge.debugInstance = bridge;
    addTearDown(() {
      AppPlatform.debugIsWeb = null;
      OfflineBridge.debugInstance = null;
    });
    for (final supported in [true, false]) {
      bridge.supported = supported;
      expect(AppFeatures.downloads, supported);
      expect(kDownloadsEnabled, supported);
      expect([
        AppFeatures.backup,
        AppFeatures.localSongs,
        AppFeatures.storyShare,
        AppFeatures.rehearsal,
        AppFeatures.equalizer,
        AppFeatures.support,
        AppFeatures.inAppUpdate,
        AppFeatures.storeReview,
        AppFeatures.dailyNotification,
        AppFeatures.homeWidget,
      ], everyElement(isFalse));
    }
  });

  test('la vibración se ofrece en el teléfono y no en un navegador', () {
    expect(AppFeatures.haptics, isTrue);
    AppPlatform.debugIsWeb = true;
    addTearDown(() => AppPlatform.debugIsWeb = null);
    expect(AppFeatures.haptics, isFalse);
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
