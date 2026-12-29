import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:church_of_christ/ui/widgets/download_feedback.dart';

/// «Mezcla»: una fila por voz real del canto con volumen, solo, silencio y
/// desfase.
class ChoralMixSection extends StatelessWidget {
  final ChoralPracticeModel model;
  const ChoralMixSection({super.key, required this.model});

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    final accent = AppPalette.accentOnOf(context);
    final mode = model.listenMode;
    final scheme = Theme.of(context).colorScheme;
    final content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text('MEZCLA',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: muted)),
      ),
      // Modo de escucha respecto de «Tu voz». Con solo o silencios puestos a
      // mano no hay segmento marcado; «Todas» siempre vuelve a oírlo todo.
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<ListenMode>(
          segments: const [
            ButtonSegment(value: ListenMode.all, label: Text('Todas'), icon: Icon(Icons.groups_rounded)),
            ButtonSegment(value: ListenMode.mine, label: Text('Mi voz'), icon: Icon(Icons.headphones)),
            ButtonSegment(value: ListenMode.withoutMine, label: Text('Sin mi voz'), icon: Icon(Icons.mic_rounded)),
          ],
          selected: mode == ListenMode.custom ? const {} : {mode},
          emptySelectionAllowed: true,
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            visualDensity: VisualDensity.compact,
            foregroundColor: scheme.onSurface,
            selectedForegroundColor: scheme.onSurface,
            selectedBackgroundColor: scheme.secondary.withValues(alpha: 0.24),
            side: BorderSide(color: muted.withValues(alpha: 0.5)),
          ),
          onSelectionChanged: (s) {
            if (s.isEmpty) return;
            Haptics.select();
            model.setListenMode(s.single);
          },
        ),
      ),
      if (mode == ListenMode.custom)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('Mezcla personalizada · «Todas» vuelve a oír todo', style: TextStyle(fontSize: 12, color: muted)),
        ),
      const SizedBox(height: 4),
      for (final l in model.mix)
        _VoiceRow(model: model, level: l, accent: accent, muted: muted, mine: l.track.song == model.current.song),
    ]);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GlassSurface(padding: const EdgeInsets.fromLTRB(12, 14, 12, 8), child: content),
    );
  }
}

class _VoiceRow extends StatelessWidget {
  final ChoralPracticeModel model;
  final VoiceLevel level;
  final Color accent;
  final Color muted;

  /// `true` en la fila de «Tu voz»: se resalta.
  final bool mine;
  const _VoiceRow(
      {required this.model, required this.level, required this.accent, required this.muted, this.mine = false});

  @override
  Widget build(BuildContext context) {
    final l = level;
    final silent = l.muted || (!l.soloed && model.mix.any((x) => x.soloed));
    final ms = l.offset.inMilliseconds;
    final nameColor = silent ? muted : (mine ? accent : null);
    final rows = Column(children: [
      Row(children: [
        Icon(mine ? Icons.person_rounded : Icons.mic_none, size: 20, color: silent ? muted : (mine ? accent : null)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [
              TextSpan(
                  text: l.track.voice, style: TextStyle(color: nameColor, fontWeight: mine ? FontWeight.w700 : null)),
              if (mine)
                TextSpan(
                    text: '  Tu voz', style: TextStyle(fontSize: 11, color: silent ? muted : accent, letterSpacing: 0.4)),
            ])),
            // Debajo del nombre: a su lado no cabe con texto grande.
            Text(silent ? 'Silenciada' : '${(l.volume * 100).round()} %', style: TextStyle(fontSize: 12, color: muted)),
          ]),
        ),
        IconButton(
          tooltip: l.soloed ? 'Quitar solo' : 'Solo esta voz',
          isSelected: l.soloed,
          color: l.soloed ? accent : null,
          icon: const Icon(Icons.headphones),
          onPressed: () {
            Haptics.select();
            model.solo(l.track);
          },
        ),
        IconButton(
          tooltip: l.muted ? 'Activar' : 'Silenciar',
          isSelected: l.muted,
          color: l.muted ? accent : null,
          icon: const Icon(Icons.volume_off),
          onPressed: () {
            Haptics.select();
            model.mute(l.track);
          },
        ),
      ]),
      Row(children: [
        Expanded(
          child: Semantics(
            label: 'Volumen de ${l.track.voice}',
            child: Slider(value: l.volume, onChanged: (v) => model.setVolume(l.track, v)),
          ),
        ),
        TextButton(
          onPressed: () => _offsetSheet(context),
          child: Text(ms == 0 ? 'Desfase' : 'Desfase ${ms > 0 ? '+' : ''}$ms ms'),
        ),
      ]),
    ]);
    if (!mine) return rows;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      padding: const EdgeInsets.fromLTRB(8, 2, 0, 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.6)),
      ),
      child: rows,
    );
  }

  Future<void> _offsetSheet(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        builder: (ctx) {
          var value = level.offset.inMilliseconds.toDouble();
          return StatefulBuilder(
            builder: (ctx, setState) => SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Desfase de ${level.track.voice}', style: Theme.of(ctx).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text('Adelanta o atrasa esta voz si no suena alineada',
                      style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(ctx))),
                  Slider(
                    min: -200,
                    max: 200,
                    divisions: 40,
                    value: value,
                    label: '${value.round()} ms',
                    onChanged: (v) {
                      setState(() => value = v);
                      model.setOffset(level.track, Duration(milliseconds: v.round()));
                    },
                  ),
                  Text('${value.round() > 0 ? '+' : ''}${value.round()} ms'),
                ]),
              ),
            ),
          );
        },
      );
}

/// Sin todas las voces en el teléfono: aviso y «Descargar todas las voces».
class ChoralDownloadAllCard extends StatefulWidget {
  final ChoralPracticeModel model;
  const ChoralDownloadAllCard({super.key, required this.model});

  @override
  State<ChoralDownloadAllCard> createState() => _ChoralDownloadAllCardState();
}

class _ChoralDownloadAllCardState extends State<ChoralDownloadAllCard> {
  bool _busy = false;

  Future<void> _download() async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final downloads = widget.model.downloads;
    setState(() => _busy = true);
    try {
      final r = await widget.model.downloadMissing();
      if (r != null && downloads != null) {
        showDownloadResult(messenger, downloads, r, retry: _download);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.model.missingVoices.length;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GlassSurface(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Descarga todas las voces para mezclarlas'),
          const SizedBox(height: 4),
          Text(n == 1 ? 'Falta 1 voz' : 'Faltan $n voces',
              style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: _busy ? null : _download,
            icon: _busy
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.download_rounded),
            label: const Text('Descargar todas las voces'),
          ),
        ]),
      ),
    );
  }
}
