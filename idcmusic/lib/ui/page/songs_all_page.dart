import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/provider/provider_widget.dart';
import 'package:church_of_christ/provider/view_state_widget.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/result_section.dart';
import 'package:church_of_christ/ui/widgets/songItem.dart';
import 'package:church_of_christ/ui/widgets/song_list_controls.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';

class SongsAllCarousel extends StatelessWidget {
  final bool recently;
  final String strTitle;
  const SongsAllCarousel({super.key, this.recently = false, this.strTitle = "Todas las canciones"});

  @override
  Widget build(BuildContext context) {
    return AmbientPage(
      child: Column(children: [
        GlassTitleBar(title: strTitle),
        Expanded(
          child: ProviderWidget<SongListModel>(
            model: SongListModel(recently: recently),
            onModelReady: (model) => model.initData(),
            builder: (context, model, _) {
              if (model.busy) return const ViewStateBusyWidget();
              final songs = withoutChoral(convertResponseToListSong(model.list["resources"] ?? []));
              if (songs.isEmpty) {
                final error = model.viewStateError;
                return model.error && error != null
                    ? ViewStateErrorWidget(error: error, onPressed: model.initData)
                    : ViewStateEmptyWidget(onPressed: model.initData);
              }
              return SongListFilter(
                screenKey: recently ? 'songs_recent' : 'songs_all',
                songs: songs,
                builder: (context, visible, controls) => Column(children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: GlassSurface(
                      blur: false,
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Align(alignment: Alignment.centerLeft, heightFactor: 1, child: controls),
                    ),
                  ),
                  Expanded(
                    child: ListPanel(
                      child: SmartRefresher(
                        controller: model.refreshController,
                        header: const WaterDropHeader(),
                        onRefresh: () async {
                          await model.refresh();
                          if (context.mounted) model.showErrorMessage(context);
                        },
                        child: ListView.builder(
                          padding: EdgeInsets.only(top: 6, bottom: AmbientPage.bottomPadding(context)),
                          itemCount: visible.length,
                          itemBuilder: (context, index) => SongItem(song: visible[index], songs: visible, index: index),
                        ),
                      ),
                    ),
                  ),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }
}
