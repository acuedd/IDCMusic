import 'package:church_of_christ/ui/page/rehearsal/metronome_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/reference_note_page.dart';
import 'package:church_of_christ/ui/page/rehearsal/vocal_monitor_page.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:flutter/material.dart';

/// Una herramienta de ensayo que se abre sin elegir un canto.
class RehearsalTool {
  final IconData icon;
  final String label;

  /// Para qué sirve, en pocas palabras.
  final String hint;
  final WidgetBuilder page;
  const RehearsalTool({required this.icon, required this.label, required this.hint, required this.page});
}

/// Las herramientas disponibles. Una entrada nueva aparece en el inicio de
/// Ensayo y en «Práctica coral».
List<RehearsalTool> rehearsalTools(BuildContext context) => [
      RehearsalTool(
        icon: Icons.timer_outlined,
        label: 'Metrónomo',
        hint: 'Pulso visual y sonoro',
        page: (_) => const MetronomePage(),
      ),
      RehearsalTool(
        icon: Icons.music_note_rounded,
        label: 'Nota de referencia',
        hint: 'Da el tono',
        page: (_) => const ReferenceNotePage(),
      ),
      if (AppFeatures.pitchMonitor)
        RehearsalTool(
          icon: Icons.mic_none_rounded,
          label: 'Monitor vocal',
          hint: 'Afina tu voz',
          page: (_) => const VocalMonitorPage(),
        ),
    ];
