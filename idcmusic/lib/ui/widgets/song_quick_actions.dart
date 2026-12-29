import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/text_scale.dart';
import 'package:flutter/material.dart';

/// Una acción de [SongQuickActions].
class SongQuickAction {
  final IconData icon;
  final String label;

  /// Lo que hace el botón ahora, para el lector de pantalla y el tooltip.
  final String description;

  /// Ya hecha: resaltada, y tocarla la deshace.
  final bool active;
  final VoidCallback onTap;

  const SongQuickAction(
      {required this.icon, required this.label, required this.description, this.active = false, required this.onTap});
}

/// Fila de hasta cuatro botones iguales, con el icono sobre el rótulo. Con la
/// letra agrandada queda solo el icono.
class SongQuickActions extends StatelessWidget {
  final List<SongQuickAction> actions;
  const SongQuickActions({super.key, required this.actions});

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, action) in actions.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _QuickButton(action)),
        ],
      ]);
}

class _QuickButton extends StatelessWidget {
  final SongQuickAction action;
  const _QuickButton(this.action);

  @override
  Widget build(BuildContext context) {
    final accent = AppPalette.accentOnOf(context);
    return Semantics(
      button: true,
      label: action.description,
      onTap: action.onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: action.description,
        // La hoja ya desenfoca lo de detrás.
        child: GlassSurface(
          layer: GlassLayer.raised,
          blur: false,
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            height: 64,
            color: action.active ? accent.withValues(alpha: 0.22) : null,
            child: InkWell(
              onTap: action.onTap,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(action.icon, size: 22, color: action.active ? accent : null),
                if (!isLargeText(context)) ...[
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(action.label,
                          maxLines: 1, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
