import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/collections_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/name_cleaner.dart';
import 'package:church_of_christ/provider/provider_widget.dart';
import 'package:church_of_christ/provider/view_state_widget.dart';
import 'package:church_of_christ/ui/page/album_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/grid_cover_cell.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';

/// Orden de la rejilla; [recent] es el que entrega el catálogo.
enum AlbumOrder {
  recent('Recientes'),
  alpha('A–Z'),
  byArtist('Por artista');

  final String label;
  const AlbumOrder(this.label);

  /// Copia de [albums] en este orden, sin distinguir mayúsculas ni acentos.
  List<Collection> sorted(List<Collection> albums) {
    if (this == recent) return albums;
    final rows = [
      for (final a in albums)
        (album: a, name: normalizeName(a.name_collection ?? ''), artist: normalizeName(a.fullname ?? '')),
    ];
    rows.sort((a, b) {
      final byArtist = this == AlbumOrder.byArtist ? a.artist.compareTo(b.artist) : 0;
      return byArtist != 0 ? byArtist : a.name.compareTo(b.name);
    });
    return [for (final r in rows) r.album];
  }
}

/// «Álbumes»: todos, en una rejilla que se reordena sin volver a pedirlos.
class AlbumGridCarousel extends StatelessWidget {
  const AlbumGridCarousel({super.key});

  @override
  Widget build(BuildContext context) {
    return AmbientPage(
      maxWidth: double.infinity,
      child: ProviderWidget<AlbumModel>(
        model: AlbumModel(),
        onModelReady: (model) => model.initData(),
        builder: (context, model, _) {
          final albums = CollectionModel.fromJson(model.list).collections;
          for (final a in albums) {
            a.name_collection = cleanName(a.name_collection);
            a.fullname = cleanName(a.fullname);
          }
          return _AlbumGrid(model: model, albums: albums);
        },
      ),
    );
  }
}

class _AlbumGrid extends StatefulWidget {
  final AlbumModel model;
  final List<Collection> albums;
  const _AlbumGrid({required this.model, required this.albums});

  @override
  State<_AlbumGrid> createState() => _AlbumGridState();
}

class _AlbumGridState extends State<_AlbumGrid> {
  AlbumOrder _order = AlbumOrder.recent;

  @override
  Widget build(BuildContext context) {
    final n = widget.albums.length;
    final showCount = !widget.model.busy && n > 0;
    return Column(children: [
      GlassTitleBar(title: 'Álbumes', subtitle: showCount ? '$n ${n == 1 ? 'álbum' : 'álbumes'}' : null),
      Expanded(child: _content(context)),
    ]);
  }

  Widget _content(BuildContext context) {
    final model = widget.model;
    final catalog = context.select<HomeModel?, Catalog?>((h) => h?.catalog);
    if (model.busy) return const ViewStateBusyWidget();
    if (widget.albums.isEmpty) {
      final error = model.viewStateError;
      return model.error && error != null
          ? ViewStateErrorWidget(error: error, onPressed: model.initData)
          : ViewStateEmptyWidget(onPressed: model.initData);
    }
    final albums = _order.sorted(widget.albums);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: SizedBox(
          width: double.infinity,
          child: GlassSurface(
            blur: false,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Wrap(spacing: 8, children: [
              for (final o in AlbumOrder.values)
                ChoiceChip(
                  label: Text(o.label),
                  selected: o == _order,
                  onSelected: (_) => setState(() => _order = o),
                ),
            ]),
          ),
        ),
      ),
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final grid = coverGridLayout(context, box.maxWidth, AmbientPage.bottomPadding(context));
          return SmartRefresher(
            controller: model.refreshController,
            header: const WaterDropHeader(),
            onRefresh: () async {
              await model.refresh();
              if (context.mounted) model.showErrorMessage(context);
            },
            child: GridView.builder(
              padding: grid.padding,
              gridDelegate: grid.delegate,
              itemCount: albums.length,
              itemBuilder: (context, i) => _cell(context, albums[i], grid.cell, catalog),
            ),
          );
        }),
      ),
    ]);
  }

  Widget _cell(BuildContext context, Collection album, double size, Catalog? catalog) {
    final songs = catalog?.songsOfCollection(album).length ?? 0;
    final author = album.fullname ?? '';
    return GridCoverCell(
      cover: CoverArt(
          imageUrl: album.path_image, label: album.name_collection ?? '', seed: album.id, size: size, radius: 0),
      title: album.name_collection ?? '',
      subtitle: [
        if (author.isNotEmpty) author,
        if (songs > 0) '$songs ${songs == 1 ? 'canto' : 'cantos'}',
      ].join(' · '),
      onTap: () => Navigator.push(context, SlideLeftRouteBuilder(AlbumsPage(album))),
    );
  }
}
