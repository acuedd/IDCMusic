import 'package:church_of_christ/model/choral_practice.dart';
import 'package:church_of_christ/model/choral_practice_model.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/performance_model.dart';
import 'package:church_of_christ/model/rehearsal_progress_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/player/audio/audio_engine.dart';
import 'package:church_of_christ/perf/performance_tier.dart';
import 'package:church_of_christ/player/rehearsal/just_audio_rehearsal_engine.dart';
import 'package:church_of_christ/player/rehearsal/rehearsal_engine.dart';
import 'package:church_of_christ/service/file_opener.dart';
import 'package:church_of_christ/ui/widgets/ambient_background.dart';
import 'package:church_of_christ/ui/widgets/choral_mix_section.dart';
import 'package:church_of_christ/ui/widgets/choral_section_chips.dart';
import 'package:church_of_christ/ui/widgets/choral_transport_panel.dart';
import 'package:church_of_christ/ui/widgets/glass_surface.dart';
import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/sheet_music_actions.dart';
import 'package:church_of_christ/ui/widgets/song_notes_sheet.dart';
import 'package:church_of_christ/ui/widgets/speed_sheet.dart';
import 'package:church_of_christ/utils/anims/page_route_anim.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// Motor de mezcla con el tick y la tolerancia del nivel de rendimiento.
RehearsalEngine Function() rehearsalEngineFactoryFor(BuildContext context) {
  final profile = context.read<PerformanceModel?>()?.profile ?? PerformanceProfile.forTier(PerformanceTier.high);
  return () => JustAudioRehearsalEngine(tick: profile.rehearsalTick, tolerance: profile.rehearsalTolerance);
}

/// Modo práctica coral: con todas las voces descargadas, la mezcla de voces
/// (volumen, solo, silencio y desfase por voz); si no, una voz a la vez.
/// Bucle A–B, secciones, velocidad, tono, cuenta de entrada y la letra.
class ChoralPracticePage extends StatefulWidget {
  final ChoralSong song;

  /// Voz pedida explícitamente; si es null se usa la guardada.
  final ChoralTrack? initial;

  /// Motor de mezcla (tests); por defecto el de just_audio.
  final RehearsalEngine Function()? engineFactory;

  /// Abre las partituras en PDF (tests); por defecto el canal nativo.
  final FileOpener fileOpener;

  const ChoralPracticePage(
      {super.key, required this.song, this.initial, this.engineFactory, this.fileOpener = const MethodChannelFileOpener()});

  static Future<void> open(BuildContext context, ChoralSong song, {ChoralTrack? initial}) =>
      Navigator.of(context).push(SlideLeftRouteBuilder(ChoralPracticePage(song: song, initial: initial)));

  @override
  State<ChoralPracticePage> createState() => _ChoralPracticePageState();
}

class _ChoralPracticePageState extends State<ChoralPracticePage> {
  late final ChoralPracticeModel _model;
  late final LyricsRepository _lyrics;
  Future<Map<dynamic, dynamic>>? _annotations;
  String? _annotationsFor;

  @override
  void initState() {
    super.initState();
    DownloadModel? downloads;
    try {
      downloads = context.read<DownloadModel>();
    } on ProviderNotFoundException {
      downloads = null;
    }
    final LocalPathResolver? local = downloads?.localPathFor;
    try {
      _lyrics = context.read<LyricsRepository>();
    } on ProviderNotFoundException {
      _lyrics = LyricsRepository();
    }
    _model = ChoralPracticeModel(
      songModel: context.read<SongModel>(),
      song: widget.song,
      prefs: ChoralPrefs.prefs,
      localPathOf: local,
      initial: widget.initial,
      engineFactory: widget.engineFactory ?? rehearsalEngineFactoryFor(context),
      downloads: downloads,
    );
    // Cada práctica suma al progreso del canto (si el modo ensayo lo provee).
    // En una microtarea: el aviso llega mientras se desmonta la página.
    final progress = context.read<RehearsalProgressModel?>();
    if (progress != null) {
      _model.onSessionEnd =
          (voice, practiced) => Future.microtask(() => progress.recordSession(widget.song.key, voice, practiced));
    }
    // Fuera del build: start() toca la cola de SongModel y notifica.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _model.start();
    });
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  Future<Map<dynamic, dynamic>> _annotationsOf(Song song) {
    final id = '${song.songid}';
    if (_annotations == null || _annotationsFor != id) {
      _annotationsFor = id;
      _annotations = _lyrics.annotationsFor(id);
    }
    return _annotations!;
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ChoralPracticeModel>.value(
      value: _model,
      child: Consumer<ChoralPracticeModel>(builder: (context, m, _) {
        final muted = AppPalette.mutedOf(context);
        return Scaffold(
          appBar: AppBar(
            title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(m.song.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text('Práctica coral · ${m.song.tracks.length} voces', style: TextStyle(fontSize: 12, color: muted)),
            ]),
            actions: [
              if (AppFeatures.rehearsal)
                SheetMusicActions(songKey: m.song.key, title: m.song.title, opener: widget.fileOpener),
              IconButton(
                tooltip: 'Mis notas',
                icon: const Icon(Icons.edit_note_rounded),
                onPressed: () => SongNotesSheet.show(context, m.current.song),
              ),
            ],
          ),
          body: AmbientBackground(child: Stack(children: [
            ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
              _Panel(title: 'Tu voz', children: [
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final t in m.song.tracks)
                    ChoiceChip(
                      label: Text(t.voice),
                      selected: t.song == m.current.song,
                      onSelected: (_) {
                        if (t.song == m.current.song) return;
                        Haptics.select();
                        m.selectVoice(t);
                      },
                    ),
                ]),
                if (m.mixing)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Tu voz se resalta en la mezcla y es la que manda en «Mi voz» y «Sin mi voz»',
                        style: TextStyle(fontSize: 12, color: muted)),
                  ),
              ]),
              if (m.mixing)
                ChoralMixSection(model: m)
              else if (AppFeatures.rehearsal && m.downloads != null && m.song.tracks.length >= 2 && m.missingVoices.isNotEmpty)
                ChoralDownloadAllCard(model: m),
              const SizedBox(height: 12),
              _Progress(model: m),
              const SizedBox(height: 8),
              _Transport(model: m),
              const SizedBox(height: 12),
              _LoopControls(model: m),
              const SizedBox(height: 12),
              _SpeedPitch(model: m),
              const SizedBox(height: 12),
              LyricsCard(song: m.current.song, future: _annotationsOf(m.current.song)),
            ]),
            if (m.countdown != null)
              Positioned.fill(
                child: GestureDetector(
                  onTap: m.cancelCountIn,
                  child: ColoredBox(
                    color: Colors.black54,
                    child: Center(
                      child: Semantics(
                        liveRegion: true,
                        child: Text('${m.countdown}',
                            style: const TextStyle(fontSize: 120, fontWeight: FontWeight.w800, color: Colors.white)),
                      ),
                    ),
                  ),
                ),
              ),
          ])),
        );
      }),
    );
  }
}

/// Grupo de controles con su título.
class _Panel extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Panel({required this.title, required this.children});

  @override
  Widget build(BuildContext context) => GlassSurface(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title.toUpperCase(),
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: AppPalette.mutedOf(context))),
          const SizedBox(height: 8),
          ...children,
        ]),
      );
}

String _fmt(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Barra de progreso con los marcadores A y B.
class _Progress extends StatelessWidget {
  final ChoralPracticeModel model;
  const _Progress({required this.model});

  @override
  Widget build(BuildContext context) {
    final accent = AppPalette.accentOnOf(context);
    // Los tiempos van sobre el fondo, donde el gris no se lee en Vidrio claro.
    final timeStyle = TextStyle(
        fontSize: 12, color: isGlass(context) ? Theme.of(context).colorScheme.onSurface : AppPalette.mutedOf(context));
    return StreamBuilder<Object?>(
      stream: model.transportChanges,
      builder: (context, _) {
        // Mientras carga la otra voz no hay duración: barra en 0 y «--:--».
        final known = model.duration != null && model.duration! > Duration.zero;
        final dur = known ? model.duration! : Duration.zero;
        final pos = known ? model.position : Duration.zero;
        final max = known ? dur.inMilliseconds.toDouble() : 1.0;
        double frac(Duration d) => (d.inMilliseconds / max).clamp(0.0, 1.0);
        return Column(children: [
          LayoutBuilder(builder: (context, c) {
            const pad = 24.0; // el Slider deja este margen a cada lado
            final w = c.maxWidth - pad * 2;
            Widget marker(String label, Duration at) => Positioned(
                  left: pad + w * frac(at) - 8,
                  top: 0,
                  child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: accent)),
                );
            return SizedBox(
              height: 56,
              child: Stack(children: [
                Positioned.fill(
                  top: 12,
                  child: Slider(
                    value: pos.inMilliseconds.clamp(0, max.toInt()).toDouble(),
                    max: max,
                    onChanged: !known
                        ? null
                        : (v) => model.seek(Duration(milliseconds: v.round())),
                  ),
                ),
                if (model.loopA != null) marker('A', model.loopA!),
                if (model.loopB != null) marker('B', model.loopB!),
              ]),
            );
          }),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(children: [
              Text(known ? _fmt(pos) : '--:--', style: timeStyle),
              const Spacer(),
              Text(known ? _fmt(dur) : '--:--', style: timeStyle),
            ]),
          ),
        ]);
      },
    );
  }
}

/// [ChoralTransportPanel] al día con lo que suena.
class _Transport extends StatelessWidget {
  final ChoralPracticeModel model;
  const _Transport({required this.model});

  @override
  Widget build(BuildContext context) {
    context.watch<SongModel>();
    // En mezcla el estado viene del motor de ensayo, no de SongModel.
    return StreamBuilder<Object?>(
      stream: model.transportChanges,
      builder: (context, _) {
        final a = model.loopA, b = model.loopB;
        return ChoralTransportPanel(
          playing: model.isPlaying,
          aSet: a != null,
          bSet: b != null,
          aAt: a == null ? null : _fmt(a),
          bAt: b == null ? null : _fmt(b),
          onPlayPause: model.playOrPause,
          onA: model.setA,
          onB: model.setB,
          onBack10: model.skipBack,
          onForward10: model.skipForward,
        );
      },
    );
  }
}

class _LoopControls extends StatelessWidget {
  final ChoralPracticeModel model;
  const _LoopControls({required this.model});

  Future<void> _askName(BuildContext context) async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Guardar como sección'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: ctrl, autofocus: true, decoration: const InputDecoration(hintText: 'Nombre')),
          const SizedBox(height: 8),
          Wrap(spacing: 6, children: [
            for (final s in ChoralPracticeModel.sectionSuggestions)
              ActionChip(label: Text(s), onPressed: () => Navigator.of(ctx).pop(s)),
          ]),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(ctrl.text), child: const Text('Guardar')),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) await model.saveSection(name);
  }

  @override
  Widget build(BuildContext context) {
    final m = model;
    final muted = AppPalette.mutedOf(context);
    final hasLoop = m.loopA != null && m.loopB != null;
    return _Panel(title: 'Bucle y secciones', children: [
      Text(
        !hasLoop
            ? 'Toca A y B para repetir un tramo'
            : '${_fmt(m.loopA!)} – ${_fmt(m.loopB!)} · ${m.isLooping ? 'vuelta ${m.passesDone + 1} de ${m.repeat}' : 'detenido'}',
        style: TextStyle(fontSize: 13, color: muted),
      ),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        PopupMenuButton<int>(
          tooltip: 'Repeticiones',
          initialValue: m.repeat,
          onSelected: m.setRepeat,
          itemBuilder: (_) => [for (var i = 1; i <= 10; i++) PopupMenuItem(value: i, child: Text('$i ${i == 1 ? 'vez' : 'veces'}'))],
          child: Chip(avatar: const Icon(Icons.repeat, size: 18), label: Text('× ${m.repeat}')),
        ),
        FilterChip(
          label: const Text('Pausa 2 s'),
          selected: m.pauseBetween > Duration.zero,
          onSelected: m.setPauseBetween,
        ),
        ActionChip(
          avatar: const Icon(Icons.timer_outlined, size: 18),
          label: const Text('Cuenta 1-2-3-4'),
          onPressed: m.countIn,
        ),
        if (hasLoop) ...[
          ActionChip(
            avatar: const Icon(Icons.bookmark_add_outlined, size: 18),
            label: const Text('Guardar como sección'),
            onPressed: () => _askName(context),
          ),
          ActionChip(label: const Text('Quitar bucle'), onPressed: m.clearLoop),
        ],
      ]),
      if (m.sections.isNotEmpty) ...[
        const SizedBox(height: 6),
        ChoralSectionChips(model: m),
      ],
    ]);
  }
}

class _SpeedPitch extends StatelessWidget {
  final ChoralPracticeModel model;
  const _SpeedPitch({required this.model});

  @override
  Widget build(BuildContext context) {
    final m = model;
    final songSpeed = context.watch<SongModel>().speed;
    final speed = m.mixing ? m.speed : songSpeed;
    final muted = AppPalette.mutedOf(context);
    final st = m.semitones;
    return _Panel(title: 'Velocidad y tono', children: [
      Row(children: [
        const Icon(Icons.speed, size: 20),
        const SizedBox(width: 8),
        const Expanded(child: Text('Velocidad')),
        IconButton(
          tooltip: 'Más lento',
          onPressed: speed <= ChoralPracticeModel.minSpeed ? null : () => m.setSpeed(speed - SongModel.speedStep),
          icon: const Icon(Icons.remove_circle_outline),
        ),
        SizedBox(width: 56, child: Text(speedLabel(speed), textAlign: TextAlign.center)),
        IconButton(
          tooltip: 'Más rápido',
          onPressed: speed >= ChoralPracticeModel.maxSpeed ? null : () => m.setSpeed(speed + SongModel.speedStep),
          icon: const Icon(Icons.add_circle_outline),
        ),
      ]),
      Row(children: [
        Icon(Icons.music_note, size: 20, color: m.pitchAvailable ? null : muted),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Tono', style: TextStyle(color: m.pitchAvailable ? null : muted)),
            if (!m.pitchAvailable)
              Text('No disponible en este dispositivo', style: TextStyle(fontSize: 12, color: muted)),
          ]),
        ),
        IconButton(
          tooltip: 'Bajar un semitono',
          onPressed: !m.pitchAvailable || st <= ChoralPracticeModel.minSemitones ? null : () => m.setSemitones(st - 1),
          icon: const Icon(Icons.remove_circle_outline),
        ),
        SizedBox(
            width: 56,
            child: Text(st == 0 ? 'Original' : (st > 0 ? '+$st' : '$st'),
                textAlign: TextAlign.center, style: TextStyle(color: m.pitchAvailable ? null : muted))),
        IconButton(
          tooltip: 'Subir un semitono',
          onPressed: !m.pitchAvailable || st >= ChoralPracticeModel.maxSemitones ? null : () => m.setSemitones(st + 1),
          icon: const Icon(Icons.add_circle_outline),
        ),
      ]),
    ]);
  }
}
