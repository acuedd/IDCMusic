import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Un trozo de letra: un rótulo de sección («Coro», «Estrofa 2») o una
/// estrofa de varios versos.
class LyricBlock {
  const LyricBlock.heading(this.text) : lines = const [];
  const LyricBlock.stanza(this.lines) : text = null;

  final String? text;
  final List<String> lines;
  bool get isHeading => text != null;
}

/// Convierte la anotación del backend (markdown ligero) en bloques.
/// Quita el encabezado «Letra» inicial y las marcas de énfasis.
List<LyricBlock> parseLyrics(String raw) {
  final lines = raw.replaceAll('\\n', '\n').split('\n');
  final blocks = <LyricBlock>[];
  var stanza = <String>[];
  void flush() {
    if (stanza.isNotEmpty) {
      blocks.add(LyricBlock.stanza(List.unmodifiable(stanza)));
      stanza = [];
    }
  }

  for (final rawLine in lines) {
    final line = rawLine.replaceAll(RegExp(r'\*\*|__'), '').trimRight();
    final heading = RegExp(r'^\s*#{1,6}\s*(.+?)\s*$').firstMatch(line);
    if (heading != null) {
      flush();
      final title = heading.group(1)!;
      if (blocks.isEmpty && title.toLowerCase() == 'letra') continue;
      blocks.add(LyricBlock.heading(title));
    } else if (line.trim().isEmpty) {
      flush();
    } else {
      stanza.add(line.trim());
    }
  }
  flush();
  return blocks;
}

String lyricsAsPlainText(List<LyricBlock> blocks) => blocks
    .map((b) => b.isHeading ? b.text!.toUpperCase() : b.lines.join('\n'))
    .join('\n\n');

/// Tarjeta de letra bajo los controles del reproductor: muestra el comienzo
/// con un degradado y abre la letra completa en una hoja al tocarla.
class LyricsCard extends StatelessWidget {
  const LyricsCard({super.key, required this.song, required this.future});

  final Song song;
  final Future<Map<dynamic, dynamic>> future;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<dynamic, dynamic>>(
      future: future,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null || data['valido'] != 1 || data['first_annotation'] == null) {
          return const SizedBox.shrink();
        }
        final blocks = parseLyrics(data['first_annotation'].toString());
        if (blocks.isEmpty) return const SizedBox.shrink();
        final surface = AppPalette.surface2Of(context);
        final muted = AppPalette.mutedOf(context);
        final accent = AppPalette.accentOnOf(context);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Material(
            color: surface,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => LyricsSheet.show(context, song: song, blocks: blocks),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.lyrics_outlined, size: 18, color: accent),
                        const SizedBox(width: 8),
                        Text('Letra',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: muted)),
                        const Spacer(),
                        Icon(Icons.open_in_full_rounded, size: 16, color: muted),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Vista previa: unas líneas y un degradado hacia la tarjeta.
                    ShaderMask(
                      shaderCallback: (rect) => LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: const [Colors.black, Colors.black, Colors.transparent],
                        stops: const [0, 0.55, 1],
                      ).createShader(Rect.fromLTWH(0, 0, rect.width, rect.height)),
                      blendMode: BlendMode.dstIn,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 150),
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.topCenter,
                            maxHeight: double.infinity,
                            child: LyricsBody(blocks: blocks, fontSize: 16, lineHeight: 1.55, stanzaGap: 14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Ver letra completa',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: accent)),
                        const SizedBox(width: 4),
                        Icon(Icons.expand_more_rounded, size: 18, color: accent),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// La letra en sí: estrofas centradas y rótulos de sección en naranja.
class LyricsBody extends StatelessWidget {
  const LyricsBody({
    super.key,
    required this.blocks,
    this.fontSize = 19,
    this.lineHeight = 1.6,
    this.stanzaGap = 22,
  });

  final List<LyricBlock> blocks;
  final double fontSize;
  final double lineHeight;
  final double stanzaGap;

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.bodyLarge?.color;
    final accent = AppPalette.accentOnOf(context);
    final children = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      if (i > 0) children.add(SizedBox(height: b.isHeading ? stanzaGap * 1.3 : stanzaGap));
      if (b.isHeading) {
        children.add(Text(
          b.text!.toUpperCase(),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: fontSize * 0.68, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: accent),
        ));
      } else {
        children.add(Text(
          b.lines.join('\n'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: fontSize, height: lineHeight, fontWeight: FontWeight.w500, color: textColor),
        ));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}

/// Hoja con la letra completa: cabecera con la canción, texto grande
/// centrado, tamaño de letra ajustable y copiar al portapapeles.
class LyricsSheet extends StatefulWidget {
  const LyricsSheet({super.key, required this.song, required this.blocks});

  final Song song;
  final List<LyricBlock> blocks;

  static Future<void> show(BuildContext context, {required Song song, required List<LyricBlock> blocks}) {
    Haptics.light();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LyricsSheet(song: song, blocks: blocks),
    );
  }

  @override
  State<LyricsSheet> createState() => _LyricsSheetState();
}

class _LyricsSheetState extends State<LyricsSheet> {
  static const _sizes = [17.0, 20.0, 24.0];
  int _size = 1;

  @override
  Widget build(BuildContext context) {
    final dark = AppPalette.isDark(context);
    final bg = dark ? AppPalette.surface : AppPalette.surfaceLight;
    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);
    return DraggableScrollableSheet(
      initialChildSize: 0.92,
      minChildSize: 0.5,
      maxChildSize: 0.97,
      expand: false,
      builder: (context, controller) {
        return Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: muted.withAlpha(120), borderRadius: BorderRadius.circular(2)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 8, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.song.title ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(widget.song.author ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, color: muted)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tamaño del texto',
                      icon: Icon(Icons.text_fields_rounded, color: _size == 1 ? muted : accent),
                      onPressed: () {
                        Haptics.select();
                        setState(() => _size = (_size + 1) % _sizes.length);
                      },
                    ),
                    IconButton(
                      tooltip: 'Copiar letra',
                      icon: Icon(Icons.copy_rounded, color: muted),
                      onPressed: () async {
                        Haptics.select();
                        await Clipboard.setData(ClipboardData(text: lyricsAsPlainText(widget.blocks)));
                        if (!context.mounted) return;
                        ScaffoldMessenger.maybeOf(context)
                            ?.showSnackBar(const SnackBar(content: Text('Letra copiada'), duration: Duration(seconds: 2)));
                      },
                    ),
                    IconButton(
                      tooltip: 'Cerrar',
                      icon: Icon(Icons.close_rounded, color: muted),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: dark ? AppPalette.divider : AppPalette.dividerLight),
              Expanded(
                child: ListView(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(28, 28, 28, 48),
                  children: [
                    LyricsBody(blocks: widget.blocks, fontSize: _sizes[_size]),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
