import 'package:church_of_christ/ui/widgets/splash_scene.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:flutter/material.dart';

/// Pantalla de arranque. Continúa el splash nativo (mismo emblema y fondo)
/// con la entrada del nombre y el lema, y pasa a la app sola: sin botón
/// «Saltar». Se queda al menos [minHold]; con «reducir movimiento» no anima
/// nada y dura [reducedHold].
class SplashPage extends StatefulWidget {
  static const Duration minHold = Duration(milliseconds: 1800);
  static const Duration reducedHold = Duration(milliseconds: 1200);

  /// Qué hacer al terminar; por defecto navega a la app. Pensado para tests.
  final VoidCallback? onDone;

  const SplashPage({super.key, this.onDone});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with TickerProviderStateMixin {
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  late final AnimationController _progress =
      AnimationController(vsync: this, duration: SplashPage.minHold);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      _intro.value = 1;
      _progress.value = 1;
    } else {
      _intro.forward();
      _pulse.repeat();
      _progress.forward();
    }
    Future<void>.delayed(reduce ? SplashPage.reducedHold : SplashPage.minHold).then((_) {
      if (!mounted) return;
      (widget.onDone ?? () => goToIndex(context))();
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    _pulse.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PopScope(
        canPop: false,
        child: SplashScene(intro: _intro, pulse: _pulse, progress: _progress),
      ),
    );
  }
}
