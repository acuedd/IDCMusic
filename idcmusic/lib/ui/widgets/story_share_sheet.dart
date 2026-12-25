import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Hoja «Compartir como estado»: vista previa de la tarjeta, elección de
/// estilo y botón para mandarla a la hoja del sistema.
///
/// Es la única pieza que conecta la UI con [StoryShareService]: lee la letra
/// guardada una vez al abrir y pasa al servicio el canto y el estilo.
class StoryShareSheet extends StatefulWidget {
  const StoryShareSheet({super.key, required this.song, required this.service, required this.lyricsCache});

  final Song song;
  final StoryShareService service;
  final LyricsCache lyricsCache;

  static Future<void> show(BuildContext context, Song song, {StoryShareService? service, LyricsCache? lyricsCache}) {
    final cache = lyricsCache ?? _appLyricsCache(context);
    final height = math.min(MediaQuery.sizeOf(context).height * 0.88, 680.0);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.isDark(context) ? AppPalette.surface : AppPalette.surfaceLight,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SizedBox(
        height: height,
        child: StoryShareSheet(song: song, service: service ?? StoryShareService(), lyricsCache: cache),
      ),
    );
  }

  /// La misma caché de letras que usa el reproductor; sin proveedor (tests)
  /// una propia sobre el mismo archivo.
  static LyricsCache _appLyricsCache(BuildContext context) {
    try {
      return context.read<LyricsRepository>().cache;
    } on ProviderNotFoundException {
      return LyricsCache();
    }
  }

  @override
  State<StoryShareSheet> createState() => _StoryShareSheetState();
}

class _StoryShareSheetState extends State<StoryShareSheet> {
  StoryStyle _style = StoryStyle.dark;
  List<String> _lyricLines = const [];
  ui.Image? _cover;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadLyrics();
    _loadCover();
  }

  @override
  void dispose() {
    _cover?.dispose();
    super.dispose();
  }

  Future<void> _loadLyrics() async {
    final id = '${widget.song.songid ?? ''}';
    if (id.isEmpty) return;
    try {
      final data = await widget.lyricsCache.read(id);
      if (data == null) return;
      final lines = parseLyrics('${data['first_annotation']}')
          .where((b) => !b.isHeading)
          .expand((b) => b.lines)
          .where((l) => l.trim().isNotEmpty)
          .take(StoryCard.maxLyricLines)
          .toList();
      if (mounted) setState(() => _lyricLines = lines);
    } catch (_) {
      // Sin letra el chip «Con letra» simplemente no aparece.
    }
  }

  Future<void> _loadCover() async {
    final image = await widget.service.loadCover(widget.song);
    if (!mounted) {
      image?.dispose();
      return;
    }
    setState(() => _cover = image);
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      await widget.service.share(widget.song, _style, lyricLines: _lyricLines);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      debugPrint('StoryShareSheet: $e');
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('No se pudo crear el estado')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    final styles = StoryStyle.values.where((s) => s != StoryStyle.lyrics || _lyricLines.isNotEmpty);
    // Mensajero propio: el SnackBar de error se ve encima de la hoja y no
    // debajo de la barrera del modal.
    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(children: [
              Container(
                  width: 36, height: 4, decoration: BoxDecoration(color: muted, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 14),
              const Text('Compartir como estado', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Imagen para Instagram, Facebook o WhatsApp', style: TextStyle(fontSize: 13, color: muted)),
              const SizedBox(height: 16),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 9 / 16,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: FittedBox(
                        child: StoryCard(song: widget.song, style: _style, cover: _cover, lyricLines: _lyricLines),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
                for (final s in styles)
                  ChoiceChip(
                    label: Text(s.label),
                    selected: _style == s,
                    onSelected: _busy ? null : (_) => setState(() => _style = s),
                  ),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _share,
                  icon: _busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.ios_share_rounded),
                  label: const Text('Compartir estado'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
