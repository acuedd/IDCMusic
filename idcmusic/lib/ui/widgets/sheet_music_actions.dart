import 'package:church_of_christ/model/sheet_music_model.dart';
import 'package:church_of_christ/service/file_opener.dart';
import 'package:church_of_christ/ui/page/rehearsal/sheet_music_page.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Acciones «Partitura» del AppBar de la práctica: abrir (o importar si no hay)
/// y, con partitura, el menú Reemplazar / Quitar. Sin [SheetMusicModel] en el
/// árbol no muestra nada.
class SheetMusicActions extends StatelessWidget {
  final String songKey;
  final String title;
  final FileOpener opener;

  const SheetMusicActions({super.key, required this.songKey, required this.title, this.opener = const MethodChannelFileOpener()});

  @override
  Widget build(BuildContext context) {
    final model = context.watch<SheetMusicModel?>();
    if (model == null) return const SizedBox.shrink();
    final sheet = model.of(songKey);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(
        tooltip: sheet == null ? 'Partitura: importar' : 'Partitura',
        icon: const Icon(Icons.library_music),
        onPressed: () => sheet == null ? _import(context, model) : _open(context, sheet),
      ),
      if (sheet != null)
        PopupMenuButton<String>(
          tooltip: 'Opciones de partitura',
          onSelected: (v) => v == 'replace' ? _import(context, model) : _remove(context, model),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'replace', child: Text('Reemplazar')),
            PopupMenuItem(value: 'remove', child: Text('Quitar')),
          ],
        ),
    ]);
  }

  Future<void> _open(BuildContext context, SheetMusic sheet) async {
    if (sheet.kind == SheetKind.image) return SheetMusicPage.open(context, sheet, title);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await opener.open(sheet.path, 'application/pdf');
    if (!ok) messenger.showSnackBar(const SnackBar(content: Text('No hay una app para abrir PDF')));
  }

  Future<void> _import(BuildContext context, SheetMusicModel model) async {
    final messenger = ScaffoldMessenger.of(context);
    String? message;
    try {
      if (await model.importFor(songKey) != null) message = 'Partitura guardada';
    } on SheetMusicTooLarge {
      message = 'La partitura pasa de 25 MB';
    } catch (e) {
      debugPrint('Partitura: no se pudo importar ($e)');
      message = 'No se pudo importar la partitura';
    }
    if (message != null) messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _remove(BuildContext context, SheetMusicModel model) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Quitar la partitura?'),
        content: const Text('Se borra del teléfono; puedes volver a importarla.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Quitar')),
        ],
      ),
    );
    if (ok == true) await model.remove(songKey);
  }
}
