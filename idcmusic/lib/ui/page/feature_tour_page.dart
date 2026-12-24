import 'package:church_of_christ/ui/page/equalizer_page.dart';
import 'package:church_of_christ/ui/page/saved_messages_page.dart';
import 'package:church_of_christ/ui/page/stats_page.dart';
import 'package:church_of_christ/utils/feature_tour.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Recorrido por las novedades de la versión, parada por parada, con los
/// pasos para llegar a cada función. Se abre solo una vez tras actualizar
/// ([showIfPending]) y siempre desde General › Acerca de ([open]).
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

  bool get _last => _page == widget.stops.length - 1;

  void _next() {
    if (_last) {
      Navigator.of(context).pop();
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
      case TourAction.none:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppPalette.mutedOf(context);
    final n = widget.stops.length;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text('NOVEDADES $kFeatureTourVersion · ${_page + 1} DE $n',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.1, color: muted)),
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
                itemBuilder: (context, i) => _StopView(stop: widget.stops[i], onAction: _runAction),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Column(
                children: [
                  _Dots(count: n, current: _page),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.colorScheme.secondary,
                        foregroundColor: theme.colorScheme.onSecondary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      onPressed: _next,
                      child: Text(_last ? 'Listo' : 'Siguiente'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StopView extends StatelessWidget {
  final TourStop stop;
  final void Function(TourAction) onAction;
  const _StopView({required this.stop, required this.onAction});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = AppPalette.accentOnOf(context);
    final muted = AppPalette.mutedOf(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), shape: BoxShape.circle),
            child: Icon(stop.icon, color: accent, size: 32),
          ),
          const SizedBox(height: 16),
          Text(stop.title, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: theme.colorScheme.onSurface)),
          const SizedBox(height: 8),
          Text(stop.body, style: TextStyle(fontSize: 15, height: 1.45, color: muted)),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            decoration: BoxDecoration(color: AppPalette.surface2Of(context), borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CÓMO LLEGAR', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: muted)),
                const SizedBox(height: 8),
                for (var i = 0; i < stop.steps.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
                          child: Text('${i + 1}',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: theme.colorScheme.onSecondary)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(stop.steps[i],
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
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: accent, side: BorderSide(color: accent)),
                onPressed: () => onAction(stop.action),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Abrir ahora'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  final int count;
  final int current;
  const _Dots({required this.count, required this.current});

  @override
  Widget build(BuildContext context) {
    final accent = AppPalette.accentOnOf(context);
    final off = AppPalette.isDark(context) ? AppPalette.divider : AppPalette.dividerLight;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == current ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(color: i == current ? accent : off, borderRadius: BorderRadius.circular(3)),
          ),
      ],
    );
  }
}
