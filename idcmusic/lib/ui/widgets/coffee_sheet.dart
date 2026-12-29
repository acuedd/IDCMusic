import 'package:church_of_christ/config/routes.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/service/coffee_store.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Hoja «Invítame un café»: 1, 3 o 5 cafés como compra única por Google Play.
class CoffeeSheet extends StatefulWidget {
  const CoffeeSheet({super.key});

  static Future<void> show(BuildContext context) {
    final support = context.read<SupportModel>();
    if (support.status == SupportStatus.unavailable) support.load();
    return showModalBottomSheet<void>(
      context: context,
      // Ya dibuja su propio tirador.
      showDragHandle: false,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => ChangeNotifierProvider.value(value: support, child: const CoffeeSheet()),
    );
  }

  /// Texto bajo el precio de cada opción.
  static String hint(int cups) => switch (cups) {
        1 => 'Gracias',
        3 => 'Una semana de servidor',
        5 => 'Un mes de hosting',
        _ => '',
      };

  @override
  State<CoffeeSheet> createState() => _CoffeeSheetState();
}

class _CoffeeSheetState extends State<CoffeeSheet> {
  String _selected = SupportModel.defaultProductId;
  late final SupportModel _support;

  @override
  void initState() {
    super.initState();
    _support = context.read<SupportModel>();
    _support.thanks.addListener(_onThanks);
  }

  @override
  void dispose() {
    _support.thanks.removeListener(_onThanks);
    super.dispose();
  }

  void _onThanks() {
    final cups = _support.thanks.value;
    if (cups == null || !mounted) return;
    _support.acknowledgeThanks();
    final nav = Navigator.of(context);
    nav.pop();
    nav.pushNamed(RouteName.thanks, arguments: cups);
  }

  @override
  Widget build(BuildContext context) {
    final support = context.watch<SupportModel>();
    final scheme = Theme.of(context).colorScheme;
    final isDark = AppPalette.isDark(context);
    final muted = AppPalette.mutedOf(context);
    final accent = scheme.secondary;
    final onAccent = isDark ? AppPalette.bg : Colors.white;
    final items = support.items;
    final chosen = support.byId(_selected) ?? (items.isEmpty ? null : items[items.length ~/ 2]);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 12 + bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 40, height: 4, decoration: BoxDecoration(color: AppPalette.faint, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 18),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(22)),
            child: Icon(Icons.coffee_outlined, size: 38, color: onAccent),
          ),
          const SizedBox(height: 10),
          const Text('Invítame un café', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text(
            'Acaplayer no tiene anuncios ni suscripción. Lo que aportes se destina a los '
            'servidores que alojan la música y a seguir mejorando la app.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, height: 1.45, color: isDark ? const Color(0xFFD9D1CA) : AppPalette.textLight),
          ),
          const SizedBox(height: 18),
          switch (support.status) {
            SupportStatus.loading => const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5))),
              ),
            SupportStatus.unavailable => _Unavailable(onRetry: support.load),
            SupportStatus.ready => Column(children: [
                Row(children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _Option(
                        product: items[i],
                        selected: items[i].id == chosen?.id,
                        popular: items[i].id == SupportModel.defaultProductId,
                        onTap: () => setState(() => _selected = items[i].id),
                      ),
                    ),
                  ],
                ]),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: onAccent,
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                    ),
                    onPressed: chosen == null || support.purchasing ? null : () => support.buy(chosen),
                    icon: support.purchasing
                        ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: onAccent))
                        : const Icon(Icons.play_arrow_rounded),
                    label: Text(chosen == null ? 'Colaborar' : 'Colaborar con ${chosen.price}'),
                  ),
                ),
              ]),
          },
          if (support.error != null) ...[
            const SizedBox(height: 12),
            Text(support.error!, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: scheme.error)),
          ],
          const SizedBox(height: 14),
          Text(
            'Pago único a través de Google Play. No es una suscripción y no desbloquea nada: '
            'la app seguirá siendo igual para todos.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, height: 1.4, color: muted),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Ahora no', style: TextStyle(color: muted, fontSize: 14)),
          ),
        ]),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  final CoffeeProduct product;
  final bool selected;
  final bool popular;
  final VoidCallback onTap;
  const _Option({required this.product, required this.selected, required this.popular, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = AppPalette.isDark(context);
    final accent = scheme.secondary;
    final muted = AppPalette.mutedOf(context);
    final onAccent = isDark ? AppPalette.bg : Colors.white;
    final accentText = isDark ? AppPalette.accentOnOf(context) : accent;
    final bg = selected
        ? Color.lerp(isDark ? AppPalette.surface2 : AppPalette.surfaceLight, accent, isDark ? .25 : .10)!
        : (isDark ? AppPalette.surface2 : AppPalette.surfaceLight);
    return Semantics(
      button: true,
      selected: selected,
      label: '${product.label}, ${product.price}',
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
        Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: selected ? accent : (isDark ? AppPalette.outline : AppPalette.dividerLight), width: selected ? 2 : 1),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 16, 6, 14),
              child: Column(children: [
                Text(product.label, style: TextStyle(fontSize: 12, color: selected ? accentText : muted)),
                const SizedBox(height: 6),
                Text(product.price,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text(CoffeeSheet.hint(product.cups),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(fontSize: 11, height: 1.2, color: selected ? accentText : muted)),
              ]),
            ),
          ),
        ),
        if (popular)
          Positioned(
            top: -10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(999)),
              child: Text('POPULAR',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: .5, color: onAccent)),
            ),
          ),
      ]),
    );
  }
}

class _Unavailable extends StatelessWidget {
  final VoidCallback onRetry;
  const _Unavailable({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    return Column(children: [
      Icon(Icons.storefront_outlined, size: 32, color: muted),
      const SizedBox(height: 8),
      Text(
        'Google Play no está disponible ahora mismo. Revisa la conexión o que la app esté instalada desde Play Store.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, height: 1.4, color: muted),
      ),
      const SizedBox(height: 8),
      TextButton(onPressed: onRetry, child: const Text('Reintentar')),
    ]);
  }
}
