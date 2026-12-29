import 'package:church_of_christ/model/home_notices_model.dart';
import 'package:church_of_christ/model/support_model.dart';
import 'package:church_of_christ/ui/widgets/coffee_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Fila discreta en Inicio, cada ~30 días de uso, que invita a colaborar con un café.
/// Se pinta como el aviso de «sin conexión»: nunca interrumpe la música.
class SupportReminder extends StatelessWidget {
  const SupportReminder({super.key});

  /// Decide si Inicio debe pintarla (sin provider, en iOS o fuera de plazo: no).
  static bool due(BuildContext context) {
    final support = context.watch<SupportModel?>();
    return support != null && support.shouldRemind;
  }

  @override
  Widget build(BuildContext context) {
    final support = context.read<SupportModel>();
    // Responder aquí también espacia los demás avisos de Inicio.
    void answered() {
      support.snoozeReminder();
      context.read<HomeNoticesModel?>()?.markCoffeeAnswered();
    }

    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: GlassSurface(
        blur: false,
        borderRadius: BorderRadius.circular(12),
        padding: const EdgeInsets.fromLTRB(12, 2, 0, 2),
        child: Row(
          children: [
            Icon(Icons.coffee_outlined, size: 18, color: accent),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '¿Te sirve Acaplayer? Un café ayuda a pagar los servidores.',
                style: TextStyle(fontSize: 12, color: muted),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: () {
                answered();
                CoffeeSheet.show(context);
              },
              child: const Text('Colaborar'),
            ),
            IconButton(
              tooltip: 'Ahora no',
              iconSize: 18,
              visualDensity: VisualDensity.compact,
              onPressed: answered,
              icon: Icon(Icons.close, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
