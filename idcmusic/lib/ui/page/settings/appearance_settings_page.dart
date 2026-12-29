import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/theme_model.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/ui/page/settings/settings_scaffold.dart';
import 'package:church_of_christ/ui/widgets/radio_cell.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Ajustes › Apariencia: modo oscuro, rendimiento, animaciones, color de
/// acento, tipografía, estilo y portada del reproductor.
class AppearanceSettingsPage extends StatelessWidget {
  const AppearanceSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeModel>();
    final performance = context.watch<PerformanceModel?>();
    final forcedStill = performance != null && !performance.profile.animations;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SettingsScaffold(title: 'Apariencia', children: [
      SettingsGroup(children: [
        SwitchListTile(
          secondary: LeadIcon(isDark ? Icons.dark_mode : Icons.light_mode,
              const Color(0xFF6C7BD9)),
          title: const Text('Modo oscuro'),
          subtitle:
              MediaQuery.platformBrightnessOf(context) == Brightness.dark
                  ? const Text('Sigue el modo oscuro del teléfono')
                  : null,
          value: isDark,
          onChanged:
              MediaQuery.platformBrightnessOf(context) == Brightness.dark
                  ? null
                  : (v) => theme.switchTheme(useDarkMode: v),
        ),
        if (performance != null) _PerformanceSetting(performance),
        SwitchListTile(
          key: const ValueKey('settings-animations'),
          secondary: const LeadIcon(Icons.animation_rounded, Color(0xFF2EA8A0)),
          title: const Text('Animaciones'),
          subtitle: Text(forcedStill
              ? 'El modo ligero las mantiene apagadas'
              : theme.animations
                  ? 'Desactívalas si el teléfono va lento'
                  : 'Sin movimiento: las pantallas cambian al instante'),
          value: theme.animations && !forcedStill,
          onChanged: forcedStill ? null : theme.setAnimations,
        ),
        // Plegado: la paleta ocupa media pantalla y se cambia una vez.
        ExpansionTile(
          leading:
              const LeadIcon(Icons.palette_outlined, AppPalette.accent),
          title: const Text('Color de acento'),
          subtitle: Text(_Swatch.nameOf(theme.themeColor)),
          trailing: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
                color: theme.themeColor, shape: BoxShape.circle),
          ),
          shape: const Border(),
          collapsedShape: const Border(),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          children: [
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final c in ThemeModel.accentChoices)
                _Swatch(
                  color: c,
                  selected: theme.themeColor == c,
                  onTap: () => theme.switchTheme(color: c),
                ),
            ]),
          ],
        ),
        const ListTile(
          leading: LeadIcon(Icons.text_fields, Color(0xFF26A69A)),
          title: Text('Tipografía'),
        ),
        // Debajo del título y a todo el ancho: como trailing, con la
        // fuente del sistema agrandada aplastaba el título en vertical.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (var i = 0; i < ThemeModel.fontValueList.length; i++)
                  ButtonSegment(
                      value: i,
                      label: Text(ThemeModel.fontName(i, context))),
              ],
              selected: {theme.fontIndex},
              onSelectionChanged: (s) => theme.switchFont(s.first),
            ),
          ),
        ),
      ]),
      SettingsGroup(title: 'Estilo', children: [
        for (final (value, label) in const [
          (VisualStyle.classic, 'Clásico'),
          (VisualStyle.glass, 'Vidrio'),
        ])
          RadioCell<VisualStyle>(
            title: label,
            value: value,
            groupValue: theme.visualStyle,
            onChanged: (v) => theme.setVisualStyle(v!),
          ),
        if (performance?.tier == PerformanceTier.low)
          const _Note(
              'En teléfonos de gama baja se usa Clásico, que es más fluido. Si eliges Vidrio, se muestra sin desenfoque.'),
      ]),
      SettingsGroup(title: 'Portada del reproductor', children: [
        for (final (value, label, description) in const [
          (CoverStyle.immersive, 'Inmersiva', 'La portada llena la pantalla y se funde con los controles.'),
          (CoverStyle.framed, 'En cuadro', 'Portada enmarcada sobre luz ambiental.'),
        ]) ...[
          RadioCell<CoverStyle>(
            title: label,
            value: value,
            groupValue: theme.coverStyle,
            onChanged: (v) => theme.setCoverStyle(v!),
          ),
          _Note(description, indent: 72),
        ],
      ]),
    ]);
  }
}

/// Texto secundario bajo una opción; con [indent] 72 queda a ras de su título.
class _Note extends StatelessWidget {
  final String text;
  final double indent;
  const _Note(this.text, {this.indent = 20});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(indent, 0, 20, 12),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(text, style: TextStyle(fontSize: 12.5, color: AppPalette.mutedOf(context))),
        ),
      );
}

/// Nivel detectado en el teléfono y elección del usuario.
class _PerformanceSetting extends StatelessWidget {
  final PerformanceModel performance;
  const _PerformanceSetting(this.performance);

  static const _labels = {
    PerformanceMode.auto: 'Automático',
    PerformanceMode.light: 'Ligero',
    PerformanceMode.full: 'Completo',
  };

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ListTile(
        leading: const LeadIcon(Icons.speed_rounded, Color(0xFF42A5F5)),
        title: const Text('Rendimiento'),
        subtitle: Text('Detectado: ${performance.describeDetected()}'),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: SizedBox(
          width: double.infinity,
          child: SegmentedButton<PerformanceMode>(
            key: const ValueKey('settings-performance'),
            showSelectedIcon: false,
            segments: [
              for (final MapEntry(key: mode, value: label) in _labels.entries)
                ButtonSegment(value: mode, label: Text(label)),
            ],
            selected: {performance.mode},
            onSelectionChanged: (s) => performance.setMode(s.first),
          ),
        ),
      ),
      if (performance.modeChanged)
        const _Note('Los cambios del motor se aplican al reabrir la app'),
    ]);
  }
}

class _Swatch extends StatelessWidget {
  final MaterialColor color;
  final bool selected;
  final VoidCallback onTap;
  const _Swatch(
      {required this.color, required this.selected, required this.onTap});

  static const _names = <int, String>{
    0xFFF26B1D: 'Naranja Acaplayer',
    0xFFF44336: 'Rojo',
    0xFFE91E63: 'Rosa',
    0xFF9C27B0: 'Morado',
    0xFF673AB7: 'Violeta',
    0xFF3F51B5: 'Índigo',
    0xFF2196F3: 'Azul',
    0xFF03A9F4: 'Azul claro',
    0xFF00BCD4: 'Cian',
    0xFF009688: 'Verde azulado',
    0xFF4CAF50: 'Verde',
    0xFF8BC34A: 'Verde claro',
    0xFFCDDC39: 'Lima',
    0xFFFFEB3B: 'Amarillo',
    0xFFFFC107: 'Ámbar',
    0xFFFF9800: 'Naranja',
    0xFFFF5722: 'Naranja oscuro',
    0xFF795548: 'Marrón',
    0xFF607D8B: 'Gris azulado',
  };

  /// Nombre legible del color, para el subtítulo del ajuste y el lector de
  /// pantalla.
  static String nameOf(MaterialColor color) => _names[color.toARGB32()] ?? 'Color';

  @override
  Widget build(BuildContext context) {
    final name = nameOf(color);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: selected ? Border.all(color: Colors.white, width: 3) : null,
          ),
          child: selected
              ? const Icon(Icons.check, size: 18, color: Colors.white)
              : null,
        ),
      ),
    );
  }
}
