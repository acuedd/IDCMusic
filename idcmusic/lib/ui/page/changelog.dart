import 'package:church_of_christ/model/changelog_model.dart';
import 'package:church_of_christ/provider/provider_widget.dart';
import 'package:church_of_christ/provider/view_state_widget.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Carga el CHANGELOG.md desde GitHub y lo muestra como una tarjeta de Markdown.
class ChangelogList extends StatelessWidget {
  const ChangelogList({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: <Widget>[
          const AppBarCarrousel(title: "Novedades"),
          Expanded(
            child: ProviderWidget<ChangelogModel>(
              onModelReady: (model) async {
                await model.initData();
              },
              model: ChangelogModel(),
              builder: (context, model, child) {
                if (model.busy) {
                  return const ViewStateBusyWidget();
                } else if (model.error && model.list.isEmpty) {
                  return ViewStateErrorWidget(error: model.viewStateError!, onPressed: model.initData);
                }
                final data = (model.list["data"] ?? '') as String;
                if (model.empty || (model.idle && data.trim().isEmpty)) {
                  return Center(
                    child: Text('Sin novedades registradas',
                        style: TextStyle(fontSize: 14, color: AppPalette.mutedOf(context))),
                  );
                }
                if (!model.idle) return const ViewStateBusyWidget();
                return RefreshIndicator(
                  onRefresh: () async {
                    await model.refresh();
                    if (context.mounted) model.showErrorMessage(context);
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                    children: [
                      Material(
                        color: AppPalette.surface2Of(context),
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: MarkdownBody(
                            data: data,
                            onTapLink: (text, url, title) async {
                              if (url == null) return;
                              await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
                            },
                            styleSheet: _styleSheet(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }

  MarkdownStyleSheet _styleSheet(BuildContext context) {
    final theme = Theme.of(context);
    final body = theme.textTheme.bodyMedium?.color;
    final muted = AppPalette.mutedOf(context);
    final text = TextStyle(fontSize: 14.5, height: 1.4, color: body);
    return MarkdownStyleSheet.fromTheme(theme).copyWith(
      blockSpacing: 10,
      listIndent: 20,
      h1: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: body),
      h2: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppPalette.accentOnOf(context)),
      h2Padding: const EdgeInsets.only(top: 8),
      p: text,
      listBullet: text,
      a: TextStyle(color: AppPalette.accentOnOf(context), decoration: TextDecoration.underline),
      blockquote: TextStyle(fontSize: 14, color: muted),
    );
  }
}
