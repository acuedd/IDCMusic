import 'package:church_of_christ/model/changelog_model.dart';
import 'package:church_of_christ/model/changelog_version.dart';
import 'package:church_of_christ/provider/provider_widget.dart';
import 'package:church_of_christ/provider/view_state_widget.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/changelog_version_card.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:flutter/material.dart';

/// Novedades del CHANGELOG.md empaquetado con la app, una tarjeta por versión.
class ChangelogList extends StatelessWidget {
  /// Novedades en memoria para los tests; por defecto, las del paquete.
  final ChangelogModel? model;
  const ChangelogList({super.key, this.model});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AmbientBackground(
        child: ReadableWidth(child: SafeArea(
          child: Column(children: <Widget>[
            const AppBarCarrousel(title: "Novedades"),
            Expanded(
              child: ProviderWidget<ChangelogModel>(
                onModelReady: (model) => model.initData(),
                model: model ?? ChangelogModel(),
                builder: (context, model, child) {
                  if (model.error && model.list.isEmpty) {
                    return ViewStateErrorWidget(error: model.viewStateError!, onPressed: model.initData);
                  }
                  if (!model.idle && !model.empty) return const ViewStateBusyWidget();
                  final versions = parseChangelog((model.list['data'] ?? '') as String);
                  if (versions.isEmpty) {
                    return Center(
                      child: Text('Sin novedades registradas',
                          style: TextStyle(fontSize: 14, color: mutedOnAmbientOf(context))),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                    itemCount: versions.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    // El archivo va dentro de la app: lo primero es siempre lo
                    // que trae la versión instalada.
                    itemBuilder: (_, i) => ChangelogVersionCard(version: versions[i], current: i == 0),
                  );
                },
              ),
            ),
          ]),
        )),
      ),
    );
  }
}
