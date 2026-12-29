import 'package:flutter/material.dart';

/// Botón fijo de la hoja «Compartir como estado»; ocupado muestra el progreso.
class StoryShareButton extends StatelessWidget {
  const StoryShareButton({super.key, required this.busy, required this.asVideo, required this.onPressed});

  final bool busy;
  final bool asVideo;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 48), shape: const StadiumBorder()),
          onPressed: busy ? null : onPressed,
          icon: busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.ios_share_rounded),
          label: Text(busy && asVideo ? 'Creando vídeo…' : 'Compartir estado'),
        ),
      );
}
