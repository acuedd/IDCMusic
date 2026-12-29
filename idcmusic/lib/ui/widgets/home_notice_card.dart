import 'package:church_of_christ/model/home_notices_model.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/support_reminder.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/url.dart';
import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// El único sitio de Inicio donde asoma un aviso: el recordatorio del café,
/// calificar la app o el himnario EnUnisono. Nunca dos a la vez.
class HomeNotices extends StatelessWidget {
  /// Abren la ficha de la tienda y un enlace; los tests los sustituyen.
  final Future<void> Function()? openStore;
  final Future<void> Function(Uri uri)? openUrl;
  const HomeNotices({super.key, this.openStore, this.openUrl});

  Future<void> _rate() =>
      openStore?.call() ?? InAppReview.instance.openStoreListing(appStoreId: Url.appStoreID);

  Future<void> _open(Uri uri) => openUrl?.call(uri) ?? launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final coffeeDue = AppFeatures.support && SupportReminder.due(context);
    final model = context.watch<HomeNoticesModel?>();
    // Sin modelo (tests, pantallas sueltas) queda el café con su regla.
    if (model == null) return coffeeDue ? const SupportReminder() : const SizedBox.shrink();
    return switch (model.current(coffeeDue: coffeeDue)) {
      HomeNotice.coffee => const SupportReminder(),
      HomeNotice.rate => HomeNoticeCard(
          semanticLabel: 'Aviso para calificar la app',
          icon: Icons.star_outline,
          iconColor: const Color(0xFFF5D27A),
          title: '¿Te gusta Acaplayer?',
          text: 'Regálanos 5 estrellas. Ayuda a que más personas encuentren la app.',
          hint: const _FiveStars(),
          action: 'Calificar',
          onAction: () {
            model.answerRate(rated: true);
            _rate();
          },
          onDismiss: () => model.answerRate(rated: false),
        ),
      HomeNotice.hymnal => HomeNoticeCard(
          semanticLabel: 'Sugerencia: himnario EnUnisono',
          icon: Icons.menu_book_outlined,
          iconColor: const Color(0xFFE8C98A),
          title: '¿Necesitas un himnario?',
          text: 'Prueba EnUnisono, otra app del mismo autor.',
          hint: Text('Se abre en la tienda',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppPalette.mutedOf(context))),
          action: 'Ve con EnUnisono',
          onAction: () {
            model.answerHymnal();
            _open(Uri.parse(Url.enUnisono));
          },
          onDismiss: model.answerHymnal,
        ),
      null => const SizedBox.shrink(),
    };
  }
}

/// Tarjeta de aviso: icono, título y texto con «Ahora no» en la esquina, y
/// debajo una pista a la izquierda y la acción a la derecha.
class HomeNoticeCard extends StatelessWidget {
  final String semanticLabel;
  final IconData icon;
  final Color iconColor;
  final String title;
  final String text;
  final Widget hint;
  final String action;
  final VoidCallback onAction;
  final VoidCallback onDismiss;
  const HomeNoticeCard({
    super.key,
    required this.semanticLabel,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.text,
    required this.hint,
    required this.action,
    required this.onAction,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: semanticLabel,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: GlassSurface(
          blur: false,
          borderRadius: BorderRadius.circular(24),
          padding: const EdgeInsets.fromLTRB(14, 6, 6, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(color: iconColor, borderRadius: BorderRadius.circular(13)),
                      child: Icon(icon, size: 22, color: AppPalette.bg),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(text, style: TextStyle(fontSize: 13, height: 1.35, color: muted)),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Ahora no',
                    iconSize: 20,
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    onPressed: onDismiss,
                    icon: Icon(Icons.close, color: muted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                // Con texto grande la acción baja de línea.
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    hint,
                    FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                      onPressed: onAction,
                      child: Text(action),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Adorno de la tarjeta de calificar: no se pulsa, las estrellas se dan en la tienda.
class _FiveStars extends StatelessWidget {
  const _FiveStars();

  @override
  Widget build(BuildContext context) {
    // Más oscuro en tema claro: el amarillo pálido no se ve sobre blanco.
    final color = AppPalette.isDark(context) ? const Color(0xFFF5D27A) : const Color(0xFFA87400);
    return Semantics(
      container: true,
      label: 'Cinco estrellas',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 5; i++)
            Padding(padding: const EdgeInsets.only(right: 4), child: Icon(Icons.star, size: 20, color: color)),
        ],
      ),
    );
  }
}
