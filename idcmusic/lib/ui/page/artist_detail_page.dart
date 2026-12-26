import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/player_widget.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/ui/widgets/labeled_action_button.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Detalle de un artista: portadas, álbumes, apariciones y sus canciones.
class ArtistDetailPage extends StatelessWidget {
  final String artistName;

  /// Dentro de otra pantalla (el panel de Biblioteca): sin «Atrás», sin mini
  /// reproductor y sin `Scaffold` propios.
  final bool embedded;
  const ArtistDetailPage({super.key, required this.artistName, this.embedded = false});

  static void open(BuildContext context, String artistName) {
    Navigator.push(context, SlideLeftRouteBuilder(ArtistDetailPage(artistName: artistName)));
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<HomeModel>().catalog;
    final artist = catalog.artistNamed(artistName);

    if (artist == null) {
      return _page(
        context,
        SafeArea(
          child: Column(children: [
            if (embedded)
              Padding(padding: const EdgeInsets.all(16), child: Text(artistName, style: GetTextStyle.L(context)))
            else
              AppBarCarrousel(title: artistName),
            Expanded(child: Center(child: Text('No hay canciones de este artista', style: GetTextStyle.M(context)))),
          ]),
        ),
      );
    }

    final sorted = List<Song>.from(artist.songs)
      ..sort((a, b) {
        final c = Catalog.normalize(a.name_collection ?? '').compareTo(Catalog.normalize(b.name_collection ?? ''));
        return c != 0 ? c : Catalog.normalize(a.title ?? '').compareTo(Catalog.normalize(b.title ?? ''));
      });

    return _page(
      context,
      ListView(
        padding: EdgeInsets.zero,
        children: [
          _Hero(artist: artist, showBack: !embedded),
          _Actions(songs: sorted),
          if (artist.albums.isNotEmpty)
            _Shelf(
              title: 'Álbumes',
              count: artist.albums.length,
              cardSize: 132,
              albums: artist.albums,
              subtitleOf: (c) {
                final y = catalog.yearOf(c);
                final n = catalog.songsOfCollection(c).length;
                return '${y != null ? '$y · ' : ''}${_songs(n)}';
              },
            ),
          if (artist.appearsIn.isNotEmpty)
            _Shelf(
              title: 'Aparece en',
              count: artist.appearsIn.length,
              cardSize: 110,
              albums: artist.appearsIn,
              subtitleOf: (c) {
                final k = Catalog.normalize(c.name_collection ?? '');
                final n = artist.songs.where((s) => Catalog.normalize(s.name_collection ?? '') == k).length;
                return '${c.fullname ?? ''} · $n';
              },
            ),
          _SongsSection(artist: artist, sorted: sorted),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _page(BuildContext context, Widget content) {
    final body = ReadableWidth(child: content);
    if (embedded) return Material(color: Theme.of(context).scaffoldBackgroundColor, child: body);
    final songModel = context.watch<SongModel>();
    return Scaffold(
      bottomNavigationBar: songModel.hasSongs ? BottomAppBar(child: PlayerWidget(songModel)) : null,
      body: body,
    );
  }
}

String _songs(int n) => n == 1 ? '1 canción' : '$n canciones';

class _Hero extends StatelessWidget {
  final ArtistStats artist;
  final bool showBack;
  const _Hero({required this.artist, required this.showBack});

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final dur = Catalog.durationOf(artist.songs);
    final nAlbums = artist.albums.length;
    final info = [
      _songs(artist.songs.length),
      '$nAlbums ${nAlbums == 1 ? 'álbum' : 'álbumes'}',
      if (dur != null) Catalog.formatDuration(dur),
    ].join(' · ');
    final covers = artist.albums.take(4).toList();

    return SizedBox(
      height: 250,
      child: Stack(fit: StackFit.expand, children: [
        LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth / 2, h = box.maxHeight / 2;
          final s = w > h ? w : h;
          Widget tile(int i) {
            final c = covers.isEmpty ? null : covers[i % covers.length];
            return SizedBox(
              width: w,
              height: h,
              child: ClipRect(
                child: OverflowBox(
                  maxWidth: s,
                  maxHeight: s,
                  child: CoverArt(
                    imageUrl: c?.path_image,
                    label: c?.name_collection ?? artist.name,
                    seed: c?.id ?? artist.id,
                    size: s,
                    radius: 0,
                  ),
                ),
              ),
            );
          }

          return Column(children: [
            Row(children: [tile(0), tile(1)]),
            Row(children: [tile(2), tile(3)]),
          ]);
        }),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, bg],
              stops: const [0.2, 1.0],
            ),
          ),
        ),
        if (showBack)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 4,
            left: 8,
            child: IconButton(
              tooltip: 'Atrás',
              style: IconButton.styleFrom(backgroundColor: Colors.black38, foregroundColor: Colors.white),
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 12,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(artist.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: GetTextStyle.LXL(context)),
            const SizedBox(height: 4),
            Text(info, style: GetTextStyle.SM(context)),
          ]),
        ),
      ]),
    );
  }
}

class _Actions extends StatelessWidget {
  final List<Song> songs;
  const _Actions({required this.songs});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(children: [
        Expanded(
          child: LabeledActionButton(
            filled: true,
            onPressed: () => SongListPage.play(context, songs),
            icon: Icons.play_arrow,
            label: 'Reproducir',
          ),
        ),
        if (songs.length > 1) ...[
          const SizedBox(width: 12),
          Expanded(
            child: LabeledActionButton(
              filled: true,
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
                foregroundColor: Theme.of(context).colorScheme.onSecondaryContainer,
              ),
              onPressed: () => SongListPage.play(context, songs, shuffle: true),
              icon: Icons.shuffle,
              label: 'Aleatorio',
            ),
          ),
        ],
      ]),
    );
  }
}

class _Shelf extends StatelessWidget {
  final String title;
  final int count;
  final double cardSize;
  final List<Collection> albums;
  final String Function(Collection) subtitleOf;
  const _Shelf({
    required this.title,
    required this.count,
    required this.cardSize,
    required this.albums,
    required this.subtitleOf,
  });

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionTitle(title: title, trailing: '$count'),
      SizedBox(
        height: cardSize + 56,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: albums.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, i) {
            final c = albums[i];
            return InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.push(context, SlideLeftRouteBuilder(AlbumsPage(c))),
              child: SizedBox(
                width: cardSize,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CoverArt(
                    size: cardSize,
                    radius: 16,
                    imageUrl: c.path_image,
                    label: c.name_collection ?? '',
                    seed: c.id,
                  ),
                  const SizedBox(height: 6),
                  Text(c.name_collection ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: GetTextStyle.M(context)),
                  Text(subtitleOf(c), maxLines: 1, overflow: TextOverflow.ellipsis, style: GetTextStyle.S(context)),
                ]),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String? trailing;
  final VoidCallback? onTap;
  const _SectionTitle({required this.title, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(children: [
        Expanded(child: Text(title, style: GetTextStyle.L(context))),
        if (trailing != null)
          onTap == null
              ? Text(trailing!, style: GetTextStyle.S(context))
              : TextButton(
                  onPressed: onTap,
                  child: Text(trailing!, style: TextStyle(color: accent)),
                ),
      ]),
    );
  }
}

class _SongsSection extends StatefulWidget {
  final ArtistStats artist;
  final List<Song> sorted;
  const _SongsSection({required this.artist, required this.sorted});

  @override
  State<_SongsSection> createState() => _SongsSectionState();
}

class _SongsSectionState extends State<_SongsSection> {
  String? _tag;

  List<String> get _topTags {
    final freq = <String, int>{};
    for (final s in widget.sorted) {
      for (final t in s.tags) {
        final n = '${t.name_tag ?? ''}'.trim();
        if (n.isNotEmpty) freq[n] = (freq[n] ?? 0) + 1;
      }
    }
    final names = freq.keys.toList()..sort((a, b) => freq[b]!.compareTo(freq[a]!));
    return names.take(6).toList();
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.sorted;
    final visible = _tag == null ? all : all.where((s) => s.tags.any((t) => '${t.name_tag ?? ''}'.trim() == _tag)).toList();
    final tags = _topTags;
    final name = widget.artist.name;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _SectionTitle(
        title: 'Canciones',
        trailing: all.length > 5 ? 'Ver las ${all.length}' : null,
        onTap: () => SongListPage.open(context, title: name, songs: all),
      ),
      if (tags.isNotEmpty)
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final t in [null, ...tags])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(t ?? 'Todas'),
                    selected: _tag == t,
                    onSelected: (_) => setState(() => _tag = t),
                  ),
                ),
            ],
          ),
        ),
      for (final s in visible.take(5))
        SongItem(song: s, songs: all, index: all.indexOf(s)),
      if (visible.length > 5)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => SongListPage.open(
                context,
                title: _tag == null ? name : '$name · $_tag',
                songs: visible,
              ),
              child: Text('Ver las ${visible.length} canciones'),
            ),
          ),
        ),
    ]);
  }
}
