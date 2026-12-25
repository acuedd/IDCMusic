import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Lo que la hoja «Compartir como estado» toma de los proveedores de la app,
/// con un valor neutro cuando no hay proveedor (tests, iOS).

/// La mascota elegida para el widget; sin proveedor, ninguna.
WidgetMascot? storyWidgetMascot(BuildContext context) {
  try {
    return context.read<WidgetSettingsModel>().mascot;
  } on ProviderNotFoundException {
    return null;
  }
}

/// La misma caché de letras que usa el reproductor; sin proveedor una propia
/// sobre el mismo archivo.
LyricsCache storyAppLyricsCache(BuildContext context) {
  try {
    return context.read<LyricsRepository>().cache;
  } on ProviderNotFoundException {
    return LyricsCache();
  }
}

/// Ruta de la descarga del canto, si la hay; sin proveedor, ninguna.
String? Function(Song) storyLocalAudio(BuildContext context) {
  try {
    return context.read<DownloadModel>().localPathFor;
  } on ProviderNotFoundException {
    return (_) => null;
  }
}
