import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Agradecimiento tras un café: recibo por Google Play e insignia en Información.
class ThanksPage extends StatelessWidget {
  final int cups;
  const ThanksPage({super.key, this.cups = 1});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = AppPalette.isDark(context);
    final accent = scheme.secondary;
    final onAccent = isDark ? AppPalette.bg : Colors.white;
    final body = isDark ? const Color(0xFFD9D1CA) : AppPalette.textLight;
    return Scaffold(
      body: AmbientBackground(child: ReadableWidth(child: SafeArea(
        child: _CenteredScroll(
          padding: const EdgeInsets.fromLTRB(28, 40, 28, 28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // Sin desenfoque: detrás solo están las luces del fondo.
            GlassSurface(
              blur: false,
              borderRadius: BorderRadius.circular(40),
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? .25 : .12),
                  borderRadius: BorderRadius.circular(40),
                  border: Border.all(color: accent, width: 2),
                ),
                child: Icon(Icons.coffee_outlined, size: 60, color: isDark ? AppPalette.accentOnOf(context) : accent),
              ),
            ),
            const SizedBox(height: 22),
            Text(cups == 1 ? '¡Gracias por el café!' : '¡Gracias por los $cups cafés!',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            Text(
              'Tu aporte mantiene la música disponible para todos. Acaplayer sigue siendo '
              'gratis y sin anuncios gracias a personas como tú.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, height: 1.5, color: body),
            ),
            const SizedBox(height: 22),
            GlassSurface(
              blur: false,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(children: [
                Icon(Icons.check, color: AppPalette.successOf(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Google Play te envía el recibo por correo. En Información verás la insignia '
                    '«Colaborador» junto a los agradecimientos.',
                    style: TextStyle(fontSize: 13, height: 1.4, color: body),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: onAccent,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Volver a la música'),
              ),
            ),
          ]),
        ),
      ))),
    );
  }
}

/// Centra [child] en vertical y, si no cabe, lo deja desplazar.
class _CenteredScroll extends StatelessWidget {
  final EdgeInsets padding;
  final Widget child;
  const _CenteredScroll({required this.padding, required this.child});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight, minWidth: box.maxWidth),
            child: Center(child: Padding(padding: padding, child: child)),
          ),
        ),
      );
}
