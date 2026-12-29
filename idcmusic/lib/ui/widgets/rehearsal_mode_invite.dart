import 'package:church_of_christ/model/app_mode_model.dart';
import 'package:church_of_christ/model/choral_practice_model.dart' show ChoralPrefs;
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Tarjeta que invita a activar el modo ensayo. Se pinta vacía si la app ya
/// está en él, si no lo ofrece o si el usuario dijo «Ahora no».
class RehearsalModeInvite extends StatefulWidget {
  static const kDismissed = 'rehearsal.invite_dismissed';

  const RehearsalModeInvite({super.key});

  @override
  State<RehearsalModeInvite> createState() => _RehearsalModeInviteState();
}

class _RehearsalModeInviteState extends State<RehearsalModeInvite> {
  bool _dismissed = ChoralPrefs.prefs?.getBool(RehearsalModeInvite.kDismissed) ?? false;

  void _dismiss() {
    setState(() => _dismissed = true);
    ChoralPrefs.prefs?.setBool(RehearsalModeInvite.kDismissed, true);
  }

  void _activate(AppModeModel mode) {
    mode.setMode(AppMode.rehearsal);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text('Modo ensayo activado'),
        // Con acción, por defecto se queda hasta que la tocan.
        persist: false,
        action: SnackBarAction(label: 'Deshacer', onPressed: () => mode.setMode(AppMode.classic)),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final mode = context.watch<AppModeModel?>();
    if (mode == null || mode.rehearsal || _dismissed || !AppFeatures.rehearsal) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: GlassSurface(
        layer: GlassLayer.raised,
        blur: false,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Modo ensayo', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Mezcla las voces, sigue un plan y ten las herramientas a mano.',
              style: TextStyle(fontSize: 13, color: AppPalette.mutedOf(context))),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            FilledButton(onPressed: () => _activate(mode), child: const Text('Activar')),
            TextButton(onPressed: _dismiss, child: const Text('Ahora no')),
          ]),
        ]),
      ),
    );
  }
}
