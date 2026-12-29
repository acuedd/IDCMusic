import 'package:church_of_christ/model/artist_model.dart';
import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/name_cleaner.dart';
import 'package:church_of_christ/provider/provider_widget.dart';
import 'package:church_of_christ/provider/view_state_widget.dart';
import 'package:church_of_christ/ui/page/artist_detail_page.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/grid_cover_cell.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';

/// «Artistas»: todos, en una rejilla de retratos redondos.
class ArtistGridCarousel extends StatelessWidget {
  const ArtistGridCarousel({super.key});

  @override
  Widget build(BuildContext context) {
    return AmbientPage(
      maxWidth: double.infinity,
      child: ProviderWidget<ArtistModel>(
        model: ArtistModel(),
        onModelReady: (model) => model.initData(),
        builder: (context, model, _) {
          final authors = AuthorModel.fromJson(model.list).authors;
          final n = authors.length;
          final showCount = !model.busy && n > 0;
          return Column(children: [
            GlassTitleBar(title: 'Artistas', subtitle: showCount ? '$n ${n == 1 ? 'artista' : 'artistas'}' : null),
            Expanded(child: _content(context, model, authors)),
          ]);
        },
      ),
    );
  }

  Widget _content(BuildContext context, ArtistModel model, List<Author> authors) {
    final catalog = context.select<HomeModel?, Catalog?>((h) => h?.catalog);
    if (model.busy) return const ViewStateBusyWidget();
    if (authors.isEmpty) {
      final error = model.viewStateError;
      return model.error && error != null
          ? ViewStateErrorWidget(error: error, onPressed: model.initData)
          : ViewStateEmptyWidget(onPressed: model.initData);
    }
    return LayoutBuilder(builder: (context, box) {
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
          itemCount: authors.length,
          itemBuilder: (context, i) => _cell(context, authors[i], grid.cell, catalog),
        ),
      );
    });
  }

  Widget _cell(BuildContext context, Author author, double size, Catalog? catalog) {
    final name = cleanName(author.fullname?.toString()) ?? '';
    // Sin el catálogo todavía no se sabe cuántas tiene: no se dice «0».
    final songs = catalog == null || catalog.isEmpty ? null : catalog.artistNamed(name)?.songs.length ?? 0;
    return GridCoverCell(
      round: true,
      cover: author.path_image.isEmpty
          ? _Initials(name: name, size: size)
          : CoverArt(imageUrl: author.path_image, label: name, seed: author.id, size: size, radius: 0),
      title: name,
      subtitle: songs == null ? null : '$songs ${songs == 1 ? 'canción' : 'canciones'}',
      onTap: () => ArtistDetailPage.open(context, name),
    );
  }
}

/// Retrato de un artista sin foto: sus iniciales sobre el acento atenuado.
class _Initials extends StatelessWidget {
  final String name;
  final double size;
  const _Initials({required this.name, required this.size});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ColoredBox(
        color: Theme.of(context).colorScheme.secondary.withValues(alpha: 0.22),
        child: Center(
          child: Text(
            CoverArt.initials(name),
            // Es un dibujo: no crece con el texto del sistema.
            textScaler: TextScaler.noScaling,
            style: TextStyle(
                fontSize: size * 0.32, fontWeight: FontWeight.w900, color: AppPalette.accentOnOf(context)),
          ),
        ),
      ),
    );
  }
}
