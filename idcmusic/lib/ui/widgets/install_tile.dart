import 'package:church_of_christ/service/offline_bridge.dart';
import 'package:church_of_christ/ui/widgets/settings_group.dart';
import 'package:flutter/material.dart';

/// Entrada de Ajustes para instalar la web como aplicación. No pinta nada si ya
/// está instalada o el navegador no lo permite.
class InstallTile extends StatelessWidget {
  const InstallTile({super.key});

  static bool get available => switch (OfflineBridge.instance.installState) {
        InstallState.canInstall || InstallState.iosSafari => true,
        InstallState.standalone || InstallState.none => false,
      };

  @override
  Widget build(BuildContext context) {
    if (!available) return const SizedBox.shrink();
    final bridge = OfflineBridge.instance;
    // Safari de iPhone y iPad no tiene diálogo de instalación: se explica.
    final byHand = bridge.installState == InstallState.iosSafari;
    return ListTile(
      leading: const LeadIcon(Icons.install_mobile_outlined, Color(0xFF26A69A)),
      title: const Text('Instalar Acaplayer'),
      subtitle: Text(byHand
          ? 'Toca Compartir y luego Añadir a pantalla de inicio'
          : 'Ábrela como una aplicación, también sin conexión'),
      onTap: byHand ? null : bridge.promptInstall,
    );
  }
}
