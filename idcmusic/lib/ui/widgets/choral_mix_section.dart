import 'package:church_of_christ/model/choral_practice_model.dart';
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
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 2),
        child: Text('MEZCLA',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: muted)),
      ),
      for (final l in model.mix)
        _VoiceRow(model: model, level: l, accent: accent, muted: muted),
    ]);
  }
}

class _VoiceRow extends StatelessWidget {
  final ChoralPracticeModel model;
  final VoiceLevel level;
  final Color accent;
  final Color muted;
  const _VoiceRow({required this.model, required this.level, required this.accent, required this.muted});

  @override
  Widget build(BuildContext context) {
    final l = level;
    final silent = l.muted || (!l.soloed && model.mix.any((x) => x.soloed));
    final ms = l.offset.inMilliseconds;
    return Column(children: [
      Row(children: [
        Icon(Icons.mic_none, size: 20, color: silent ? muted : null),
        const SizedBox(width: 8),
        Expanded(child: Text(l.track.voice, style: TextStyle(color: silent ? muted : null))),
        Text('${(l.volume * 100).round()} %', style: TextStyle(fontSize: 12, color: muted)),
        IconButton(
          tooltip: 'Solo esta voz',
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
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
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
