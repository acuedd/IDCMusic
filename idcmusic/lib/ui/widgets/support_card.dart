import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/ui/widgets/coffee_sheet.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Tarjeta «Invítame un café» de Ajustes: explica por qué y abre la hoja.
class SupportCard extends StatelessWidget {
  /// Firma del autor, al pie de la tarjeta.
  static const signature = 'Hecho con ♥ por Ed Acu 👽';

  const SupportCard({super.key});

  @override
  Widget build(BuildContext context) {
    final support = context.watch<SupportModel>();
    final scheme = Theme.of(context).colorScheme;
    final isDark = AppPalette.isDark(context);
    final muted = AppPalette.mutedOf(context);
    final accent = scheme.secondary;
    final onAccent = isDark ? AppPalette.bg : Colors.white;
    final cheapest = support.cheapest;
    final foot = cheapest == null
        ? 'Pago único por Google Play'
        : 'Desde ${cheapest.price} · pago único por Google Play';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: isDark ? AppPalette.outline : AppPalette.dividerLight),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [AppPalette.mini, Color.lerp(AppPalette.mini, accent, .22)!]
                  : [AppPalette.surfaceLight, Color.lerp(AppPalette.surfaceLight, accent, .12)!],
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => CoffeeSheet.show(context),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(14)),
                    child: Icon(Icons.coffee_outlined, size: 26, color: onAccent),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Invítame un café', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 5),
                      Text(
                        'Acaplayer es gratis y sin anuncios. Los servidores que guardan la música '
                        'cuestan cada mes; un café ayuda a mantenerlos encendidos.',
                        style: TextStyle(fontSize: 13, height: 1.4, color: isDark ? const Color(0xFFD9D1CA) : AppPalette.textLight),
                      ),
                    ]),
                  ),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: Text(foot, style: TextStyle(fontSize: 12, color: muted))),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(999)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('Colaborar', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: onAccent)),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right, size: 16, color: onAccent),
                    ]),
                  ),
                ]),
                // Firma del autor: la tarjeta es donde él habla en primera persona.
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Divider(height: 1, color: muted.withValues(alpha: 0.35)),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Center(
                    // Centrado y con salto de línea: con letra grande no desborda.
                    child: Text(SupportCard.signature,
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: muted)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
