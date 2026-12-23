import 'package:church_of_christ/model/playlists_model.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Diálogos reutilizables de listas: nombrar / renombrar y confirmar borrado.
class PlaylistDialogs {
  PlaylistDialogs._();

  /// Pide un nombre. Devuelve el nombre normalizado o null si se canceló.
  static Future<String?> askName(BuildContext context,
      {String title = 'Nueva lista', String initial = ''}) {
    return showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(title: title, initial: initial),
    );
  }

  static Future<bool> confirmDelete(BuildContext context, Playlist p) async {
    final n = p.songs.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text('Eliminar lista', style: GetTextStyle.L(ctx)),
        content: Text('Se eliminará "${p.name}" ($n ${n == 1 ? "canción" : "canciones"}). '
            'Las canciones siguen disponibles en el catálogo.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  /// Crea una lista pidiendo el nombre. Devuelve la lista creada o null.
  static Future<Playlist?> createFlow(BuildContext context) async {
    final model = context.read<PlaylistsModel>();
    final name = await askName(context);
    if (name == null) return null;
    return model.create(name);
  }
}

/// Diálogo con campo de texto. StatefulWidget para que el controlador se
/// libere en `dispose`, cuando el diálogo ya salió de pantalla.
class _NameDialog extends StatefulWidget {
  final String title;
  final String initial;
  const _NameDialog({required this.title, required this.initial});

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = PlaylistsModel.normalizeName(_controller.text);
    if (name == null) {
      setState(() => _error = 'Escribe un nombre');
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(widget.title, style: GetTextStyle.L(context)),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: PlaylistsModel.maxNameLength,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(hintText: 'Nombre de la lista', errorText: _error),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(onPressed: _submit, child: const Text('Guardar')),
      ],
    );
  }
}
