import 'dart:async';

import 'package:church_of_christ/service/offline_bridge.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';

/// Franja de la web cuando hay una versión nueva lista. Se queda hasta que se
/// toque «Actualizar»: recargar sin avisar cortaría el canto que suena.
class UpdateBanner extends StatefulWidget {
  const UpdateBanner({super.key});

  @override
  State<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends State<UpdateBanner> {
  late final StreamSubscription<void> _sub;
  bool _ready = false;
  bool _applying = false;

  @override
  void initState() {
    super.initState();
    _sub = OfflineBridge.instance.updateReady.listen((_) => setState(() => _ready = true));
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  void _apply() {
    setState(() => _applying = true);
    OfflineBridge.instance.applyUpdate();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Material(
        color: AppPalette.surface2Of(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
          child: Row(
            children: [
              const Icon(Icons.system_update_alt, size: 20),
              const SizedBox(width: 12),
              const Expanded(child: Text('Hay una versión nueva')),
              TextButton(onPressed: _applying ? null : _apply, child: const Text('Actualizar')),
            ],
          ),
        ),
      ),
    );
  }
}
