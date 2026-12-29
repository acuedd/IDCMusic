import 'package:church_of_christ/utils/adaptive.dart';

import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/app_bar.dart';
import 'package:church_of_christ/ui/widgets/coffee_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Información de la app: cabecera con logo y versión, y grupos al estilo de Ajustes.
class AboutScreen extends StatefulWidget {
  /// Abre un enlace; los tests lo sustituyen.
  final Future<void> Function(Uri uri)? open;
  const AboutScreen({super.key, this.open});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  PackageInfo? _packageInfo;

  @override
  void initState() {
    super.initState();
    _initPackageInfo();
  }

  Future<void> _initPackageInfo() async {
    final PackageInfo info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() => _packageInfo = info);
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    await (widget.open?.call(uri) ?? launchUrl(uri, mode: LaunchMode.externalApplication));
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    // Puede faltar en tests; en iOS y en web no hay Play Billing.
    final support = AppFeatures.support ? context.watch<SupportModel?>() : null;
    return Scaffold(
      body: AmbientBackground(child: ReadableWidth(child: SafeArea(
        child: Column(
          children: <Widget>[
            const AppBarCarrousel(title: "Información"),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: <Widget>[
                  _Hero(info: _packageInfo),
                  SettingsGroup(title: 'La app', children: [
                    const _ExpandableRow(
                      icon: LeadIcon(Icons.gavel_outlined, Color(0xFF8D6E63)),
                      title: 'Disclaimer',
                      subtitle: 'Importante sobre la música',
                      text: Url.disclaimer,
                    ),
                    if (AppFeatures.storeReview)
                      ListTile(
                      leading: const LeadIcon(Icons.star_outline, Color(0xFFE2B93B)),
                      title: const Text('Calificar en la tienda'),
                      subtitle: const Text('¿Te gusta la app? Regálanos 5 estrellas'),
                      trailing: Icon(Icons.chevron_right, color: muted),
                      onTap: () async {
                        await InAppReview.instance.openStoreListing(appStoreId: Url.appStoreID);
                      },
                    ),
                    if (support != null)
                      ListTile(
                        leading: const LeadIcon(Icons.coffee_outlined, AppPalette.accent),
                        title: const Text('Invítame un café'),
                        subtitle: const Text('Ayuda a pagar los servidores de la música'),
                        trailing: Icon(Icons.chevron_right, color: muted),
                        onTap: () => CoffeeSheet.show(context),
                      ),
                  ]),
                  SettingsGroup(title: 'Autor', children: [
                    ListTile(
                      leading: const LeadIcon(Icons.apps, Color(0xFF42A5F5)),
                      title: const Text('Más apps del autor'),
                      subtitle: const Text('Bien diseñadas y hechas con amor'),
                      trailing: Icon(Icons.chevron_right, color: muted),
                      onTap: () => _openUrl(AppPlatform.isIOS ? Url.authorAppStore : Url.authorStore),
                    ),
                    if (AppFeatures.hymnalLink)
                      ListTile(
                        leading: const LeadIcon(Icons.menu_book_outlined, Color(0xFFE8C98A)),
                        title: const Text('¿Necesitas un himnario?'),
                        subtitle: const Text('Ve con EnUnisono'),
                        trailing: Icon(Icons.chevron_right, color: muted),
                        onTap: () => _openUrl(Url.enUnisono),
                      ),
                    ListTile(
                      leading: const LeadIcon(Icons.forum_outlined, Color(0xFF26A69A)),
                      title: const Text('Grupo de Telegram'),
                      subtitle: const Text('Platiquemos de la app'),
                      trailing: Icon(Icons.chevron_right, color: muted),
                      onTap: () => _openUrl(Url.apiTelegramGroup),
                    ),
                    ListTile(
                      leading: const LeadIcon(Icons.camera_alt_outlined, Color(0xFF9C6ADE)),
                      title: const Text('Instagram'),
                      subtitle: const Text('Conoce al autor'),
                      trailing: Icon(Icons.chevron_right, color: muted),
                      onTap: () => _openUrl(Url.apiInstagram),
                    ),
                  ]),
                  SettingsGroup(title: 'Agradecimientos', children: [
                    if (support != null && support.isSupporter)
                      ListTile(
                        leading: LeadIcon(Icons.workspace_premium_outlined, AppPalette.successOf(context)),
                        title: const Text('Colaborador'),
                        subtitle: Text(support.coffees == 1
                            ? 'Has invitado 1 café. ¡Gracias!'
                            : 'Has invitado ${support.coffees} cafés. ¡Gracias!'),
                      ),
                    const _ExpandableRow(
                      icon: LeadIcon(Icons.church_outlined, Color(0xFF6C7BD9)),
                      title: 'Iglesia de Cristo GT',
                      subtitle: 'Iglesia de Cristo en Mixco Nueva Jerusalén',
                      text: Url.strAcknoledgementChurch,
                    ),
                    const _ExpandableRow(
                      icon: LeadIcon(Icons.favorite_outline, AppPalette.accent),
                      title: 'Con gratitud',
                      subtitle: 'A personas especiales',
                      text: Url.strAcknoledgement,
                    ),
                    const _ExpandableRow(
                      icon: LeadIcon(Icons.mic_none, AppPalette.success),
                      title: 'A los artistas',
                      subtitle: 'Gracias por compartir su música',
                      text: Url.thanksToArtist,
                    ),
                    ListTile(
                      leading: const LeadIcon(Icons.description_outlined, Color(0xFF78909C)),
                      title: const Text('Licencias de software'),
                      subtitle: const Text('Bibliotecas y fuentes que usa la app'),
                      trailing: Icon(Icons.chevron_right, color: muted),
                      onTap: () => showLicensePage(
                        context: context,
                        applicationName: 'Acaplayer',
                        applicationVersion: _packageInfo?.version,
                        applicationLegalese: 'Hecho con ♥ por Ed Acu',
                      ),
                    ),
                  ]),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                    child: Text('Hecho con ♥ por Ed Acu 👽',
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: mutedOnAmbientOf(context))),
                  ),
                ],
              ),
            ),
          ],
        ),
      ))),
    );
  }
}

/// Logo, nombre, lema y la versión instalada (toca para ver las novedades).
class _Hero extends StatelessWidget {
  final PackageInfo? info;
  const _Hero({required this.info});

  @override
  Widget build(BuildContext context) {
    final version = info == null ? 'Versión …' : 'Versión ${info!.version} (build ${info!.buildNumber})';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Column(children: [
        Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          const Positioned(left: -40, right: -40, top: -30, bottom: -50, child: _Glow()),
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Image.asset('assets/icons/acamusic.png', width: 88, height: 88, fit: BoxFit.cover),
          ),
        ]),
        const SizedBox(height: 14),
        const Text('Acaplayer', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
        const SizedBox(height: 4),
        Text('Voces que adoran', style: TextStyle(fontSize: 15, color: mutedOnAmbientOf(context))),
        const SizedBox(height: 14),
        GlassSurface(
          layer: GlassLayer.raised,
          // Detrás solo está el fondo ambiental.
          blur: false,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            onTap: () => Navigator.of(context).pushNamed('/changelog'),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 10, 6),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: Text(version, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.chevron_right, size: 20, color: AppPalette.accentOnOf(context)),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Resplandor de acento tras el logo: un degradado, sin filtro.
class _Glow extends StatelessWidget {
  const _Glow();

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.secondary;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(colors: [
          accent.withValues(alpha: 0.75),
          accent.withValues(alpha: 0.35),
          accent.withValues(alpha: 0),
        ], stops: const [0, 0.6, 1]),
      ),
    );
  }
}

/// Fila que despliega su texto largo debajo, en lugar de abrir un diálogo.
class _ExpandableRow extends StatefulWidget {
  final Widget icon;
  final String title;
  final String subtitle;
  final String text;
  const _ExpandableRow({required this.icon, required this.title, required this.subtitle, required this.text});

  @override
  State<_ExpandableRow> createState() => _ExpandableRowState();
}

class _ExpandableRowState extends State<_ExpandableRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    return Column(children: [
      ListTile(
        leading: widget.icon,
        title: Text(widget.title),
        subtitle: Text(widget.subtitle),
        trailing: AnimatedRotation(
          turns: _open ? 0.5 : 0,
          duration: const Duration(milliseconds: 200),
          child: Icon(Icons.expand_more, color: muted),
        ),
        onTap: () => setState(() => _open = !_open),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: _open
            ? Padding(
                padding: const EdgeInsets.fromLTRB(60, 0, 20, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(widget.text,
                      textAlign: TextAlign.left, style: TextStyle(fontSize: 14.5, height: 1.45, color: muted)),
                ),
              )
            : const SizedBox(width: double.infinity),
      ),
    ]);
  }
}
