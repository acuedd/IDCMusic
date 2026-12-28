import 'package:church_of_christ/utils/adaptive.dart';
import 'package:church_of_christ/ui/page/devotional_page.dart';
import 'package:church_of_christ/ui/page/equalizer_page.dart';
import 'package:church_of_christ/ui/page/saved_messages_page.dart';
import 'package:church_of_christ/ui/page/settings/appearance_settings_page.dart';
import 'package:church_of_christ/ui/page/settings/home_settings_page.dart';
import 'package:church_of_christ/ui/page/settings/rehearsal_settings_page.dart';
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:church_of_christ/ui/widgets/coffee_sheet.dart';
import 'package:church_of_christ/ui/widgets/splash_scene.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/app_platform.dart';
import 'package:church_of_christ/utils/feature_tour.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Recorrido por las novedades de la versión, parada por parada, con los
/// pasos para llegar a cada función. Se abre solo una vez tras actualizar
/// ([showIfPending]) y siempre desde Ajustes › Acerca de ([open]).
class FeatureTourPage extends StatefulWidget {
  final List<TourStop> stops;
  const FeatureTourPage({super.key, this.stops = kFeatureTour});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FeatureTourPage(), fullscreenDialog: true));

  /// Si la guía de [kFeatureTourVersion] no se ha visto, la abre y la marca.
  /// No interrumpe otra pantalla que esté encima (p. ej. el aviso inicial):
  /// en ese caso queda pendiente para la próxima apertura.
  static Future<bool> showIfPending(BuildContext context) async {
    if (!await isPending()) return false;
    if (!context.mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    // La marca la pone la propia pantalla al construirse: si por lo que sea no
    // llega a mostrarse, la guía sigue pendiente para la próxima apertura.
    await open(context);
    return true;
  }

  static Future<bool> isPending() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(kFeatureTourSeen) != kFeatureTourVersion;
  }

  static Future<void> markSeen() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(kFeatureTourSeen, kFeatureTourVersion);
  }

  @override
  State<FeatureTourPage> createState() => _FeatureTourPageState();
}

class _FeatureTourPageState extends State<FeatureTourPage> {
  final _controller = PageController();
  late final List<TourStop> _stops =
      AppPlatform.isWeb ? widget.stops.where((s) => s.web).toList() : widget.stops;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    FeatureTourPage.markSeen();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _last => _page == _stops.length - 1;

  void _next() {
    if (_last) {
      Navigator.of(context).pop();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(_page + 1);
      return;
    }
    _controller.nextPage(duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
  }

  void _runAction(TourAction action) {
    switch (action) {
      case TourAction.stats:
        StatsPage.open(context);
      case TourAction.equalizer:
        EqualizerPage.open(context);
      case TourAction.savedMessages:
        SavedMessagesPage.open(context);
      case TourAction.devotional:
        DevotionalPage.open(context);
      case TourAction.rehearsalSettings:
        _push(const RehearsalSettingsPage());
      case TourAction.homeSettings:
        _push(const HomeSettingsPage());
      case TourAction.appearanceSettings:
        _push(const AppearanceSettingsPage());
      case TourAction.coffee:
        CoffeeSheet.show(context);
      case TourAction.none:
        break;
    }
  }

  void _push(Widget page) => Navigator.of(context).push(SlideLeftRouteBuilder(page));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppPalette.mutedOf(context);
    final n = _stops.length;
    final color = _stops[_page].color;
    final duration = _colorDuration(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: ReadableWidth(child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AnimatedContainer(
                        duration: duration,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text('NOVEDADES $kFeatureTourVersion · ${_page + 1} DE $n',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: _readable(color, theme.scaffoldBackgroundColor))),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(_last ? 'Cerrar' : 'Saltar', style: TextStyle(color: muted)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: n,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) => _StopView(stop: _stops[i], onAction: _runAction),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: Column(
                children: [
                  _Dots(count: n, current: _page, color: color),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        animationDuration: duration,
                        backgroundColor: color,
                        foregroundColor: _onColor(color),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: _next,
                      // El estilo va en el texto para heredar la tipografía elegida.
                      child: Text(_last ? 'Listo' : 'Siguiente',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      )),
    );
  }
}

/// Duración de los cambios de color entre paradas; cero sin animaciones.
Duration _colorDuration(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220);

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return la > lb ? (la + 0.05) / (lb + 0.05) : (lb + 0.05) / (la + 0.05);
}

/// Texto o icono sobre un relleno de [color]: blanco si se lee, si no tinta
/// oscura (ámbar, verde y azul claro).
Color _onColor(Color color) => _contrast(Colors.white, color) >= 3 ? Colors.white : AppPalette.textLight;

/// [color] como texto pequeño sobre su propio tinte al 15 % en [background]:
/// se oscurece o aclara lo justo para que se lea.
Color _readable(Color color, Color background) {
  final bg = Color.alphaBlend(color.withValues(alpha: 0.15), background);
  final towards = bg.computeLuminance() > 0.4 ? Colors.black : Colors.white;
  var ink = color;
  for (var t = 0.1; t < 1 && _contrast(ink, bg) < 4.5; t += 0.1) {
    ink = Color.lerp(color, towards, t)!;
  }
  return ink;
}

class _StopView extends StatelessWidget {
  final TourStop stop;
  final void Function(TourAction) onAction;
  const _StopView({required this.stop, required this.onAction});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppPalette.mutedOf(context);
    final badge = MediaQuery.textScalerOf(context).scale(22);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Hero(stop: stop),
          const SizedBox(height: 16),
          Text(stop.body, style: TextStyle(fontSize: 15, height: 1.45, color: theme.colorScheme.onSurface)),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            decoration: BoxDecoration(
              color: AppPalette.isDark(context) ? AppPalette.surface2 : AppPalette.surfaceLight,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CÓMO LLEGAR',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: muted)),
                const SizedBox(height: 8),
                for (final (i, step) in stop.steps.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: badge,
                          height: badge,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: stop.color, shape: BoxShape.circle),
                          child: Text('${i + 1}',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _onColor(stop.color))),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(step,
                              style: TextStyle(fontSize: 14.5, height: 1.4, color: theme.colorScheme.onSurface)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (stop.action != TourAction.none) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: stop.color,
                foregroundColor: _onColor(stop.color),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => onAction(stop.action),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Abrir ahora'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Panel de apertura: degradado del color de la parada, icono y título, con el
/// emblema de la app como marca de agua.
class _Hero extends StatelessWidget {
  final TourStop stop;
  const _Hero({required this.stop});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        // Llega al tono oscuro antes del título, para que el blanco se lea.
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.6],
          colors: [stop.color, Color.lerp(stop.color, Colors.black, 0.25)!],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 12,
            right: 12,
            child: Image.asset(
              SplashScene.emblemAsset(true),
              width: 84,
              cacheWidth: (84 * MediaQuery.devicePixelRatioOf(context)).round(),
              opacity: const AlwaysStoppedAnimation(0.12),
              excludeFromSemantics: true,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), shape: BoxShape.circle),
                  child: Icon(stop.icon, color: Colors.white, size: 38),
                ),
                const SizedBox(height: 16),
                Text(stop.title,
                    style: const TextStyle(
                        fontSize: 24, height: 1.2, fontWeight: FontWeight.w800, color: Colors.white)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  final int count;
  final int current;
  final Color color;
  const _Dots({required this.count, required this.current, required this.color});

  @override
  Widget build(BuildContext context) {
    final off = AppPalette.isDark(context) ? AppPalette.divider : AppPalette.dividerLight;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: _colorDuration(context),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == current ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(color: i == current ? color : off, borderRadius: BorderRadius.circular(3)),
          ),
      ],
    );
  }
}
