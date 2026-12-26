import 'dart:io';

/// Descargas en iOS: solo en compilaciones propias, con
/// `--dart-define=IOS_DOWNLOADS=true`. Las de la App Store salen sin ellas
/// (regla 5.2.3 de Apple).
const bool _iosDownloads = bool.fromEnvironment('IOS_DOWNLOADS');

bool get kDownloadsEnabled => !Platform.isIOS || _iosDownloads;
