import 'dart:async';

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/player_actions.dart';
import 'package:church_of_christ/utils/glass.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:provider/provider.dart';

/// Panel de mandos del reproductor: aleatorio, anterior, reproducir, siguiente
/// y repetir, y debajo [actions] sobre las mismas cinco columnas.
class PlayerControlsPanel extends StatelessWidget {
  static const double _centerColumn = 76;
  final List<PlayerAction> actions;
  const PlayerControlsPanel({super.key, required this.actions});

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      layer: GlassLayer.raised,
      borderRadius: BorderRadius.circular(34),
      padding: const EdgeInsets.all(8),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _grid(const [
          _ShuffleButton(),
          _SkipButton(forward: false),
          _PlayButton(),
          _SkipButton(forward: true),
          _RepeatButton(),
        ]),
        Divider(
          height: 9,
          thickness: 1,
          indent: 16,
          endIndent: 16,
          color: Theme.of(context).colorScheme.onSurface.withAlpha(26),
        ),
        _grid([for (final action in actions) PlayerActionButton(action)]),
      ]),
    );
  }

  static Widget _grid(List<Widget> cells) => Row(children: [
        for (final (i, cell) in cells.indexed)
          if (i == 2)
            SizedBox(width: _centerColumn, child: Center(child: cell))
          else
            Expanded(child: Center(child: cell)),
      ]);
}

Color _disabledOf(BuildContext context) => AppPalette.isDark(context) ? AppPalette.faint : Colors.grey.shade300;

class _ShuffleButton extends StatelessWidget {
  const _ShuffleButton();

  @override
  Widget build(BuildContext context) {
    final songs = context.watch<SongModel>();
    final on = songs.isShuffle;
    // Alterna el aleatorio del motor en sitio, sin cortar lo que suena.
    return _ModeButton(
      icon: Icons.shuffle,
      label: on ? 'Aleatorio: activado' : 'Aleatorio: desactivado',
      active: on,
      onTap: !songs.practiceLock && (on || songs.songs.length > 1) ? songs.toggleShuffle : null,
    );
  }
}

class _RepeatButton extends StatelessWidget {
  const _RepeatButton();

  @override
  Widget build(BuildContext context) {
    final songs = context.watch<SongModel>();
    return _ModeButton(
      icon: songs.repeat == RepeatMode.one ? Icons.repeat_one : Icons.repeat,
      label: switch (songs.repeat) {
        RepeatMode.off => 'Repetir: desactivado',
        RepeatMode.all => 'Repetir: todas',
        RepeatMode.one => 'Repetir: una',
      },
      active: songs.repeat != RepeatMode.off,
      onTap: songs.toggleLoop,
    );
  }
}

/// Icono que se enciende: en acento y con un punto debajo.
class _ModeButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;
  const _ModeButton({required this.icon, required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final accent = AppPalette.accentOnOf(context);
    final color = onTap == null
        ? _disabledOf(context)
        : active
            ? accent
            : AppPalette.mutedOf(context);
    return IconButton(
      tooltip: label,
      onPressed: onTap == null
          ? null
          : () {
              Haptics.select();
              onTap!();
            },
      icon: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        Icon(icon, size: 25, color: color),
        if (active)
          Positioned(
            key: const Key('punto-activo'),
            bottom: -6,
            child: DecoratedBox(
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: const SizedBox.square(dimension: 4),
            ),
          ),
      ]),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton();

  @override
  Widget build(BuildContext context) {
    final songs = context.watch<SongModel>();
    final accent = AppPalette.accentOnOf(context);
    final failed = songs.currentFailed;
    return SizedBox.square(
      dimension: 68,
      child: Material(
        color: accent.withAlpha(AppPalette.isDark(context) ? 46 : 30),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: songs.isBuffering && !failed
            ? Padding(
                padding: const EdgeInsets.all(20),
                child: CircularProgressIndicator(strokeWidth: 3, color: accent),
              )
            : IconButton(
                onPressed: () {
                  Haptics.light();
                  songs.playOrPause();
                },
                tooltip: failed ? 'Reintentar' : (songs.isPlaying ? 'Pausa' : 'Reproducir'),
                icon: Icon(
                  failed ? Icons.refresh : (songs.isPlaying ? Icons.pause : Icons.play_arrow),
                  size: 44,
                  color: accent,
                ),
              ),
      ),
    );
  }
}

/// Anterior o siguiente; mantenerlo pulsado retrocede o avanza rápido.
class _SkipButton extends StatefulWidget {
  final bool forward;
  const _SkipButton({required this.forward});

  @override
  State<_SkipButton> createState() => _SkipButtonState();
}

class _SkipButtonState extends State<_SkipButton> {
  static const _step = Duration(seconds: 5);
  static const _every = Duration(milliseconds: 250);
  Timer? _timer;

  void _start() {
    final songs = context.read<SongModel>();
    final total = songs.duration;
    if (total == null || total == Duration.zero) return;
    Haptics.select();
    _timer?.cancel();
    _timer = Timer.periodic(_every, (_) {
      final next = songs.position + _step * (widget.forward ? 1 : -1);
      songs.seek(next < Duration.zero ? Duration.zero : (next > total ? total : next));
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final songs = context.watch<SongModel>();
    final onTap = widget.forward ? (songs.canGoNext ? songs.next : null) : (songs.canGoPrevious ? songs.previous : null);
    // Sin tooltip en el botón: el suyo ganaría la pulsación larga y el avance
    // rápido nunca arrancaría. El rótulo queda para lectores de pantalla.
    return Semantics(
      label: widget.forward ? 'Siguiente (mantén para avanzar)' : 'Anterior (mantén para retroceder)',
      child: GestureDetector(
        onLongPressStart: (_) => _start(),
        onLongPressEnd: (_) => _stop(),
        onLongPressCancel: _stop,
        child: IconButton(
          padding: const EdgeInsets.all(4),
          onPressed: onTap,
          icon: Icon(
            widget.forward ? Icons.skip_next : Icons.skip_previous,
            size: 40,
            color: onTap == null
                ? _disabledOf(context)
                : AppPalette.isDark(context)
                    ? AppPalette.accentOnOf(context)
                    : const Color(0xFF787878),
          ),
        ),
      ),
    );
  }
}
