import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/ui/page/devotional_page.dart';
import 'package:church_of_christ/ui/page/saved_messages_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/daily_messages.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

/// «Mensaje de hoy» en Inicio: versículo o frase del día con una canción
/// sugerida. Se oculta si el ajuste está apagado.
class DailyMessageCard extends StatelessWidget {
  /// Día a mostrar (por defecto hoy); fijo en tests.
  final DateTime? day;
  const DailyMessageCard({super.key, this.day});

  /// Margen sobre la tarjeta: quien la pone al lado de otra cosa lo iguala.
  static const double topMargin = 10;

  /// Si hay mensaje que pintar (sin provider, sin cargar o apagado: no).
  static bool isVisible(BuildContext context) =>
      context.select<DailyMessageModel?, bool>((m) => m != null && m.isLoaded && m.enabled);

  @override
  Widget build(BuildContext context) {
    // Escucha también el catálogo: la canción sugerida (y con ella el botón de
    // compartir) aparece cuando HomeModel termina de cargar, no solo al crearse.
    context.watch<HomeModel?>();
    final model = context.watch<DailyMessageModel?>();
    if (model == null || !model.isLoaded || !model.enabled) return const SizedBox.shrink();
    final today = day ?? DateTime.now();
    final message = model.messageOf(today);
    final song = model.songOf(today);
    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);
    final saved = model.isSaved(message, today);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, topMargin, 20, 2),
      child: GlassSurface(
        layer: GlassLayer.raised,
        blur: false,
        padding: const EdgeInsets.fromLTRB(16, 12, 6, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.wb_twilight_outlined, size: 16, color: accent),
                const SizedBox(width: 6),
                // Título y enlace encogen: con letra grande o pantalla angosta la
                // fila no debe desbordar y dejar el marcador sin toque.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('MENSAJE DE HOY',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1, color: muted)),
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact, foregroundColor: muted),
                      onPressed: () => SavedMessagesPage.open(context),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('Mis devocionales', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: saved ? 'Quitar de guardados' : 'Guardar mensaje',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, color: saved ? accent : muted),
                  onPressed: () {
                    Haptics.select();
                    model.toggleSaved(message, today, song: song);
                  },
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => DevotionalPage.open(context, day: today),
                onLongPress: () => _copy(context, message),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(message.text,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, height: 1.35, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Text(message.isVerse ? message.source : '— ${message.source}',
                        style: TextStyle(fontSize: 12, color: muted, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Text('Leer devocional ›',
                        style: TextStyle(fontSize: 13, color: accent, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
            if (song != null) ...[
              const SizedBox(height: 10),
              _SuggestedSong(message: message, song: song),
            ],
          ],
        ),
      ),
    );
  }

  static void _copy(BuildContext context, DailyMessage m) {
    Clipboard.setData(ClipboardData(text: '«${m.text}» — ${m.source}'));
    Haptics.light();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Mensaje copiado'), duration: Duration(seconds: 2)));
  }
}

class _SuggestedSong extends StatelessWidget {
  final DailyMessage message;
  final Song song;
  const _SuggestedSong({required this.message, required this.song});

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    return Row(
      children: [
        CoverArt(imageUrl: song.pic, label: song.title ?? '', seed: song.songid, size: 40, radius: 8),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(song.title ?? '',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              Text(song.author ?? '',
                  style: TextStyle(fontSize: 11, color: muted), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Reproducir',
          icon: const Icon(Icons.play_circle_fill),
          color: AppPalette.accentOnOf(context),
          iconSize: 32,
          onPressed: () => SongListPage.play(context, [song]),
        ),
        IconButton(
          tooltip: 'Compartir mensaje',
          icon: const Icon(Icons.share_outlined),
          color: muted,
          // Va con la portada del disco para que el mensaje luzca en el chat.
          onPressed: () => Utils.shareTextWithImage(shareTextFor(message, song), song.pic),
        ),
      ],
    );
  }
}
