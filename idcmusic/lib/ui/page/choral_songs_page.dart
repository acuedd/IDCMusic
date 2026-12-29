import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/choral_practice_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/rehearsal_mode_invite.dart';
import 'package:church_of_christ/ui/widgets/rehearsal_tools_row.dart';
import 'package:church_of_christ/ui/widgets/result_section.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Lista «Práctica coral»: una fila por canto con sus voces; tocar abre el
/// modo práctica. El menú ofrece la lista plana de pistas sueltas.
class ChoralSongsPage extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Song> songs;

  const ChoralSongsPage({super.key, required this.title, required this.songs, this.subtitle});

  static void open(BuildContext context, {required String title, required List<Song> songs, String? subtitle}) {
    Navigator.of(context).push(SlideLeftRouteBuilder(ChoralSongsPage(title: title, songs: songs, subtitle: subtitle)));
  }

  @override
  Widget build(BuildContext context) {
    final groups = ChoralSongs.group(songs);
    return AmbientPage(
      child: Column(children: [
        GlassTitleBar(
          title: title,
          subtitle: '${groups.length} ${groups.length == 1 ? 'canto' : 'cantos'}'
              ' · ${songs.length} ${songs.length == 1 ? 'pista' : 'pistas'}',
          actions: [
            PopupMenuButton<String>(
              tooltip: 'Más opciones',
              onSelected: (_) => SongListPage.open(context,
                  title: title, subtitle: subtitle, songs: List.of(songs), smart: true),
              itemBuilder: (_) => const [PopupMenuItem(value: 'flat', child: Text('Ver pistas sueltas'))],
            ),
          ],
        ),
        Expanded(
          child: ListPanel(
            child: Builder(
              builder: (context) => ListView.separated(
                padding: EdgeInsets.only(top: 6, bottom: AmbientPage.bottomPadding(context)),
                // La invitación al modo ensayo y las herramientas van delante de los cantos.
                itemCount: groups.length + 1,
                separatorBuilder: (_, i) =>
                    i == 0 ? const SizedBox.shrink() : const Divider(height: 1, indent: 20, endIndent: 20),
                itemBuilder: (context, i) =>
                    i == 0 ? const _Header() : _ChoralRow(song: groups[i - 1]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => const Column(children: [
        RehearsalModeInvite(),
        Padding(padding: EdgeInsets.fromLTRB(12, 6, 12, 10), child: RehearsalToolsRow()),
      ]);
}

class _ChoralRow extends StatelessWidget {
  final ChoralSong song;
  const _ChoralRow({required this.song});

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    final n = song.tracks.length;
    return InkWell(
      onTap: () => ChoralPracticePage.open(context, song),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CoverArt(imageUrl: song.pic, label: song.title, seed: song.key, size: 50, radius: 10),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(song.title,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('$n ${n == 1 ? 'voz' : 'voces'}${song.author.isEmpty ? '' : ' · ${song.author}'}',
                  style: TextStyle(fontSize: 12, color: muted)),
              const SizedBox(height: 6),
              Wrap(spacing: 4, runSpacing: 4, children: [
                for (final t in song.tracks) VoiceChip(t.voice),
              ]),
            ]),
          ),
          Icon(Icons.chevron_right, color: muted),
        ]),
      ),
    );
  }
}

/// Etiqueta pequeña de voz (no interactiva).
class VoiceChip extends StatelessWidget {
  final String voice;
  const VoiceChip(this.voice, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: AppPalette.surface2Of(context), borderRadius: BorderRadius.circular(10)),
        child: Text(voice, style: TextStyle(fontSize: 11, color: AppPalette.mutedOf(context))),
      );
}

/// «PRÁCTICA CORAL» en el naranja de marca, para las filas de canción.
class ChoralBadge extends StatelessWidget {
  const ChoralBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: AppPalette.isDark(context) ? const Color(0xFF3A2415) : AppPalette.brandSwatch.shade50,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text('PRÁCTICA CORAL',
            style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: AppPalette.isDark(context) ? AppPalette.accentOn : AppPalette.accentLight)),
      );
}
