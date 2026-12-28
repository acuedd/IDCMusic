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

/// Texto para el aviso tras [DownloadModel.downloadMany].
String downloadResultMessage(DownloadBatchResult r) {
  if (r.blocked && r.done == 0) return const DownloadBlocked().message;
  final parts = <String>[
    '${r.done} ${r.done == 1 ? 'canción descargada' : 'canciones descargadas'}',
    if (r.failed > 0) '${r.failed} ${r.failed == 1 ? 'falló' : 'fallaron'}',
    if (r.blocked) 'se pausó sin wifi',
    if (r.reason != null) r.reason!,
  ];
  return parts.join(' · ');
}

/// Muestra el resultado de un lote. Si no se descargó nada por «Solo con
/// wifi», ofrece «Usar datos»: apaga esa preferencia y llama a [retry].
void showDownloadResult(ScaffoldMessengerState? messenger, DownloadModel downloads, DownloadBatchResult r,
    {Future<void> Function()? retry}) {
  if (messenger == null) return;
  final blocked = r.blocked && r.done == 0;
  messenger.showSnackBar(SnackBar(
    content: Text(downloadResultMessage(r)),
    duration: Duration(seconds: blocked ? 6 : 4),
    action: blocked && retry != null
        ? SnackBarAction(
            label: 'Usar datos',
            onPressed: () {
              downloads.wifiOnly = false;
              retry();
            })
        : null,
  ));
}
