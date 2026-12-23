import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:flutter/material.dart';

/// Descarga (o quita) una canción y avisa con un snackbar si no se pudo:
/// bloqueo por "Solo con wifi" o error de red.
Future<void> downloadWithFeedback(BuildContext context, DownloadModel downloads, Song song) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await downloads.download(song);
  } on DownloadBlocked catch (e) {
    messenger?.showSnackBar(SnackBar(content: Text(e.message), duration: const Duration(seconds: 4)));
  } catch (_) {
    messenger?.showSnackBar(const SnackBar(content: Text('No se pudo descargar la canción. Revisa la conexión.')));
  }
}
