import 'package:church_of_christ/model/changelog_version.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Una versión en «Novedades». La instalada ([current]) va destacada y con su
/// detalle a la vista; las demás, plegadas hasta que se tocan.
class ChangelogVersionCard extends StatefulWidget {
  final ChangelogVersion version;
  final bool current;
  const ChangelogVersionCard({super.key, required this.version, required this.current});

  @override
  State<ChangelogVersionCard> createState() => _ChangelogVersionCardState();
}

class _ChangelogVersionCardState extends State<ChangelogVersionCard> with AutomaticKeepAliveClientMixin {
  bool _open = false;

  /// La lista descarta las tarjetas que salen de la pantalla; una desplegada se
  /// conserva para no plegarse sola.
  @override
  bool get wantKeepAlive => _open;

  void _toggle() {
    setState(() => _open = !_open);
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final version = widget.version;
    final foldable = !widget.current && version.details.isNotEmpty;
    final showDetails = widget.current || _open;
    final header = Padding(
      padding: const EdgeInsets.all(16),
      child: _Header(version: version, current: widget.current, open: foldable ? _open : null),
    );
    return GlassSurface(
      layer: widget.current ? GlassLayer.raised : GlassLayer.base,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (foldable)
          Semantics(button: true, expanded: _open, child: InkWell(onTap: _toggle, child: header))
        else
          header,
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: showDetails && version.details.isNotEmpty
              ? Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: _Details(version.details))
              : const SizedBox(width: double.infinity),
        ),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  final ChangelogVersion version;
  final bool current;

  /// `null` si la tarjeta no se pliega.
  final bool? open;
  const _Header({required this.version, required this.current, required this.open});

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    final open = this.open;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(version.title, style: TextStyle(fontSize: current ? 20 : 16, fontWeight: FontWeight.w800)),
            if (current) const _CurrentBadge(),
          ]),
          if (version.date.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(version.date, style: TextStyle(fontSize: 12.5, color: muted)),
          ],
          if (version.summary.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(version.summary, style: const TextStyle(fontSize: 14.5, height: 1.4)),
          ],
          // Con el detalle a la vista, los apartados ya se leen ahí.
          if (open == false && version.sections.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(version.sections.join(' · '),
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: muted)),
          ],
        ]),
      ),
      if (open != null) Icon(open ? Icons.expand_less : Icons.expand_more, color: muted),
    ]);
  }
}

class _CurrentBadge extends StatelessWidget {
  const _CurrentBadge();

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
    return DecoratedBox(
      decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text('Tu versión',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: contrastRatio(accent, AppPalette.bg) > contrastRatio(accent, Colors.white)
                    ? AppPalette.bg
                    : Colors.white)),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  final String markdown;
  const _Details(this.markdown);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = theme.textTheme.bodyMedium?.color;
    final text = TextStyle(fontSize: 14.5, height: 1.4, color: body);
    return MarkdownBody(
      data: markdown,
      onTapLink: (text, url, title) async {
        if (url == null) return;
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      },
      styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
        blockSpacing: 10,
        listIndent: 20,
        h3: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: body),
        p: text,
        listBullet: text,
        a: TextStyle(color: AppPalette.accentOnOf(context), decoration: TextDecoration.underline),
        blockquote: TextStyle(fontSize: 14, color: AppPalette.mutedOf(context)),
      ),
    );
  }
}
