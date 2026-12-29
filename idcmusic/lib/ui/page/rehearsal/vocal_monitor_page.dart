import 'dart:async';

import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/vocal_monitor_model.dart';
import 'package:church_of_christ/player/pitch/pitch_tracker.dart';
import 'package:church_of_christ/player/tone/tone_player.dart';
import 'package:church_of_christ/service/mic_permission.dart';
import 'package:church_of_christ/ui/widgets/ambient_page.dart';
import 'package:church_of_christ/ui/widgets/bottom_action_bar.dart';
import 'package:church_of_christ/ui/widgets/cents_gauge.dart';
import 'package:church_of_christ/ui/widgets/empty_state.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/glass_title_bar.dart';
import 'package:church_of_christ/ui/widgets/labeled_action_button.dart';
import 'package:church_of_christ/ui/widgets/note_picker.dart';
import 'package:church_of_christ/ui/widgets/pitch_stability_chart.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/music_theory.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// «Monitor vocal»: dice qué nota se canta y cuánto se aparta del objetivo.
/// Solo escucha mientras está abierta y la app a la vista.
class VocalMonitorPage extends StatelessWidget {
  /// Nota con la que se abre (MIDI); sin ella compara con la más cercana.
  final int? target;

  /// Voz del canto a la que pertenece [target].
  final String? voiceLabel;

  /// Tonalidad del canto, para escribir las alteradas como en su ficha.
  final MusicalKey? tonality;

  @visibleForTesting
  final MicPermission permission;

  const VocalMonitorPage(
      {super.key, this.target, this.voiceLabel, this.tonality, this.permission = const MicPermission()});

  /// Calla lo que suene: la práctica, si se abrió desde ella, también cuando
  /// está en silencio pero a punto de seguir sola; si no, la canción.
  static Future<void> _pausePlayback(SongModel songs, ChoralPracticeModel? practice) async {
    if (practice != null) {
      await practice.holdStill();
    } else if (songs.isPlaying) {
      await songs.pause();
    }
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider<VocalMonitorModel>(
        create: (context) {
          final songs = context.read<SongModel>(), practice = context.read<ChoralPracticeModel?>();
          final model = VocalMonitorModel(
            tracker: context.read<PitchTracker>(),
            tones: context.read<TonePlayer>(),
            pausePlayback: () => _pausePlayback(songs, practice),
            permission: permission,
            target: target,
          );
          unawaited(model.start());
          return model;
        },
        child: _StopWhenHidden(
          child: AmbientPage(
            child: Column(children: [
              const GlassTitleBar(title: 'Monitor vocal'),
              Expanded(child: _Body(this)),
            ]),
          ),
        ),
      );
}

/// Deja de escuchar al pasar la app a segundo plano. Al volver sigue en pausa,
/// salvo que se haya ido a dar el permiso.
class _StopWhenHidden extends StatefulWidget {
  final Widget child;
  const _StopWhenHidden({required this.child});

  @override
  State<_StopWhenHidden> createState() => _StopWhenHiddenState();
}

class _StopWhenHiddenState extends State<_StopWhenHidden> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    final model = context.read<VocalMonitorModel>();
    _lifecycle = AppLifecycleListener(onHide: model.pause, onResume: model.recheckPermission);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Body extends StatelessWidget {
  final VocalMonitorPage page;
  const _Body(this.page);

  @override
  Widget build(BuildContext context) {
    final state = context.select<VocalMonitorModel, MonitorState>((m) => m.state);
    return switch (state) {
      MonitorState.idle => const Column(children: [_Privacy()]),
      MonitorState.listening || MonitorState.paused => ActionBarBody(
          bar: _Actions(listening: state == MonitorState.listening),
          child: Builder(
            builder: (context) => ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, AmbientPage.bottomPadding(context)),
              children: [
                _Reading(tonality: page.tonality),
                const SizedBox(height: 12),
                _Target(page),
                const SizedBox(height: 12),
                const _Stability(),
                const _Privacy(),
              ],
            ),
          ),
        ),
      MonitorState.denied || MonitorState.blocked || MonitorState.unavailable => Column(children: [
          Expanded(child: _NoMicrophone(state)),
          const SafeArea(top: false, child: _Privacy()),
        ]),
    };
  }
}

class _NoMicrophone extends StatelessWidget {
  final MonitorState state;
  const _NoMicrophone(this.state);

  @override
  Widget build(BuildContext context) {
    final model = context.read<VocalMonitorModel>();
    final failed = state == MonitorState.unavailable;
    final (label, action) = switch (state) {
      MonitorState.blocked => ('Abrir ajustes', model.openSettings),
      MonitorState.denied => ('Permitir micrófono', model.allowMicrophone),
      _ => ('Reanudar', model.start),
    };
    return EmptyState(
      icon: Icons.mic_off_rounded,
      title: failed ? 'No se pudo usar el micrófono' : 'Acaplayer necesita el micrófono para oír tu voz',
      message: failed ? 'Puede que otra app lo esté usando.' : null,
      action: FilledButton(onPressed: action, child: Text(label)),
    );
  }
}

class _Privacy extends StatelessWidget {
  const _Privacy();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Tu voz se analiza en el teléfono. No se graba ni se envía, y funciona sin conexión.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: mutedOnAmbientOf(context)),
        ),
      );
}

String _hzLabel(double hz) => '${hz.toStringAsFixed(1).replaceFirst('.', ',')} Hz';

/// «La = 440 Hz»; con decimales solo si los tiene.
String _a4Label(double a4) =>
    'La = ${a4 == a4.roundToDouble() ? a4.round() : a4.toStringAsFixed(1).replaceFirst('.', ',')} Hz';

TextStyle _titleStyle(BuildContext context) =>
    TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppPalette.mutedOf(context));

/// La nota que se canta, su frecuencia, la aguja y si está dentro del rango.
class _Reading extends StatelessWidget {
  static const _tolerance = 10;

  final MusicalKey? tonality;
  const _Reading({required this.tonality});

  @override
  Widget build(BuildContext context) {
    final (hz, midi, cents) =
        context.select<VocalMonitorModel, (double?, int?, int?)>((m) => (m.hz, m.reading?.midi, m.cents));
    final listening =
        context.select<VocalMonitorModel, bool>((m) => m.state == MonitorState.listening);
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final (verdict, icon) = switch (cents) {
      null => ('', null),
      < -_tolerance => ('Grave', Icons.arrow_downward_rounded),
      > _tolerance => ('Agudo', Icons.arrow_upward_rounded),
      _ => ('Dentro del rango', Icons.check_circle_rounded),
    };
    const figures = TextStyle(fontSize: 17, fontFeatures: [FontFeature.tabularFigures()]);
    return GlassSurface(
      layer: GlassLayer.raised,
      blur: false,
      borderRadius: BorderRadius.circular(26),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, children: [
          Text('Nota detectada', style: _titleStyle(context)),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(listening ? Icons.mic_rounded : Icons.pause_rounded, size: 16, color: onSurface),
            const SizedBox(width: 4),
            Text(listening ? 'Escuchando' : 'En pausa',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ]),
        ]),
        // Alto fijo: el panel no salta al aparecer y desaparecer la nota.
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(72),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: midi != null
                  ? Text(noteName(midi, key: tonality),
                      style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800))
                  : Text(listening ? 'Canta una nota' : '—',
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
        Wrap(alignment: WrapAlignment.center, spacing: 16, children: [
          Text(hz == null ? '' : _hzLabel(hz), style: figures),
          Text(cents == null ? '' : centsLabel(cents), style: figures.copyWith(fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        CentsGauge(cents: cents, tolerance: _tolerance),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[
            Icon(icon,
                size: 20,
                color: icon == Icons.check_circle_rounded ? AppPalette.successOf(context) : onSurface),
            const SizedBox(width: 6),
          ],
          Flexible(
              child: Text(verdict, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
        ]),
      ]),
    );
  }
}

/// La nota con la que se compara la voz.
class _Target extends StatelessWidget {
  final VocalMonitorPage page;
  const _Target(this.page);

  @override
  Widget build(BuildContext context) {
    final (target, hz, canListen) = context.select<VocalMonitorModel, (int?, double?, bool)>(
        (m) => (m.target, m.targetHz, m.canListen));
    final model = context.read<VocalMonitorModel>();
    // Con otra nota ya no es la de esa voz.
    final voice = target == page.target ? page.voiceLabel : null;
    final style = OutlinedButton.styleFrom(
      minimumSize: const Size(0, 48),
      foregroundColor: Theme.of(context).colorScheme.onSurface,
    );
    return GlassSurface(
      blur: false,
      borderRadius: BorderRadius.circular(26),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Nota objetivo', style: _titleStyle(context)),
        const SizedBox(height: 4),
        Text(
            target == null || hz == null
                ? 'La más cercana a tu voz'
                : '${noteName(target, key: page.tonality)} · ${_hzLabel(hz)}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        if (voice != null) Text(voice, style: TextStyle(color: AppPalette.mutedOf(context))),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            style: style,
            onPressed: canListen ? () => unawaited(model.listen()) : null,
            icon: const Icon(Icons.volume_up_rounded),
            label: const Text('Escuchar'),
          ),
          OutlinedButton(
            style: style,
            onPressed: () => _choose(context, model),
            child: Text(target == null ? 'Elegir nota' : 'Cambiar nota'),
          ),
        ]),
      ]),
    );
  }

  void _choose(BuildContext context, VocalMonitorModel model) => unawaited(showGlassSheet<void>(
        context,
        builder: (_) => ListenableBuilder(
          listenable: model,
          builder: (context, _) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // Sin objetivo, el selector parte de La 4 y no la fija hasta tocarla.
              NotePicker(value: model.target ?? 69, onChanged: model.setTarget, tonality: page.tonality),
              const SizedBox(height: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  foregroundColor: Theme.of(context).colorScheme.onSurface,
                ),
                onPressed: model.target == null
                    ? null
                    : () {
                        model.setTarget(null);
                        Navigator.of(context).pop();
                      },
                child: const Text('Quitar la nota objetivo', textAlign: TextAlign.center),
              ),
            ]),
          ),
        ),
      ));
}

/// Cómo se ha movido la nota en los últimos segundos.
class _Stability extends StatelessWidget {
  const _Stability();

  @override
  Widget build(BuildContext context) => GlassSurface(
        blur: false,
        borderRadius: BorderRadius.circular(26),
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Estabilidad de la nota', style: _titleStyle(context)),
          const SizedBox(height: 10),
          // Solo la gráfica sigue cada lectura; el texto, cuando cambia.
          Consumer<VocalMonitorModel>(
              builder: (_, model, __) => PitchStabilityChart(samples: model.history)),
          const SizedBox(height: 10),
          Selector<VocalMonitorModel, MonitorTrend?>(
            selector: (_, model) => model.trend,
            builder: (_, trend, __) =>
                Text(trend?.label ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
      );
}

class _Actions extends StatelessWidget {
  final bool listening;
  const _Actions({required this.listening});

  @override
  Widget build(BuildContext context) {
    final model = context.read<VocalMonitorModel>();
    final a4 = context.select<VocalMonitorModel, double>((m) => m.a4);
    const size = Size(0, 48);
    return BottomActionBar(
      secondary: Tooltip(
        message: 'Afinación de referencia del La',
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: size,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            foregroundColor: Theme.of(context).colorScheme.onSurface,
          ),
          onPressed: () => _tune(context, model),
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(_a4Label(a4))),
        ),
      ),
      primary: LabeledActionButton(
        icon: listening ? Icons.pause_rounded : Icons.play_arrow_rounded,
        label: listening ? 'Pausar' : 'Reanudar',
        filled: true,
        style: FilledButton.styleFrom(minimumSize: size),
        onPressed: listening ? model.pause : model.start,
      ),
    );
  }

  void _tune(BuildContext context, VocalMonitorModel model) => unawaited(showGlassSheet<void>(
        context,
        builder: (_) => ListenableBuilder(
          listenable: model,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
            child: Row(children: [
              _step('Bajar 1 Hz', Icons.remove_rounded, model, -1),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text('Afinación: ${_a4Label(model.a4)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
              ),
              _step('Subir 1 Hz', Icons.add_rounded, model, 1),
            ]),
          ),
        ),
      ));

  Widget _step(String label, IconData icon, VocalMonitorModel model, int by) {
    final next = model.a4 + by;
    return IconButton(
      tooltip: label,
      icon: Icon(icon),
      onPressed: next < VocalMonitorModel.minA4 || next > VocalMonitorModel.maxA4 ? null : () => model.setA4(next),
    );
  }
}
