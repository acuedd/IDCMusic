import 'dart:math' as math;
import 'dart:ui' as ui;

import 'dart:async';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/service/story_preview_player.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/service/story_video_service.dart';
import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/story_share_deps.dart';
import 'package:church_of_christ/ui/widgets/story_fragment_picker.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencia con la última posición del interruptor «Con el audio».
const kStoryWithAudio = 'story_with_audio';

/// Preferencia con la última posición del interruptor «Con la mascota».
const kStoryWithMascot = 'story_with_mascot';

/// Hoja «Compartir como estado»: vista previa de la tarjeta, elección de
/// estilo y botón para mandarla a la hoja del sistema.
///
/// Es la única pieza que conecta la UI con [StoryShareService] y
/// [StoryVideoService]: lee la letra guardada una vez al abrir y pasa al
/// servicio el canto y el estilo. Con [video] (solo Android) ofrece «Con el
/// audio», y si el vídeo no se puede crear comparte la imagen. Con el audio
/// activo deja elegir qué fragmento de 20 s se usa sobre la forma de onda
/// mientras suena en bucle, y con una
/// [mascot] del widget ofrece «Con la mascota».
class StoryShareSheet extends StatefulWidget {
  const StoryShareSheet({
    super.key,
    required this.song,
    required this.service,
    required this.lyricsCache,
    this.video,
    this.startAt,
    this.duration,
    this.previewPlayer,
    this.mascot,
    this.devotional,
  });

  final Song song;
  final StoryShareService service;
  final LyricsCache lyricsCache;

  /// Servicio de vídeo; `null` cuando la plataforma no puede crearlo.
  final StoryVideoService? video;

  /// Punto inicial propuesto para el fragmento (p. ej. la posición del
  /// reproductor); se recorta al rango válido.
  final Duration? startAt;

  /// Duración ya conocida (la del reproductor); si no, se usa la del
  /// catálogo y, en último término, se lee del propio audio.
  final Duration? duration;

  /// Fábrica del reproductor de preescucha; se crea solo al pulsar «Escuchar».
  final StoryPreviewPlayer Function()? previewPlayer;

  /// Mascota del widget de inicio; `null` o [WidgetMascot.none] no ofrecen
  /// el interruptor.
  final WidgetMascot? mascot;

  /// Texto del devocional; con él la hoja ofrece esa plantilla y abre en ella.
  final DevotionalText? devotional;

  static Future<void> show(BuildContext context, Song song,
      {StoryShareService? service,
      LyricsCache? lyricsCache,
      StoryVideoService? video,
      bool? videoSupported,
      Duration? startAt,
      Duration? duration,
      StoryPreviewPlayer Function()? previewPlayer,
      WidgetMascot? mascot,
      DevotionalText? devotional}) {
    final cache = lyricsCache ?? storyAppLyricsCache(context);
    final widgetMascot = mascot ?? storyWidgetMascot(context);
    final images = service ?? StoryShareService();
    final videoService = video ?? StoryVideoService(images: images, localAudio: storyLocalAudio(context));
    final withVideo = videoSupported ?? videoService.isSupported;
    final height = math.min(MediaQuery.sizeOf(context).height * 0.88, 680.0);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.isDark(context) ? AppPalette.surface : AppPalette.surfaceLight,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SizedBox(
        height: height,
        child: StoryShareSheet(
          song: song,
          service: images,
          lyricsCache: cache,
          video: withVideo ? videoService : null,
          startAt: startAt,
          duration: duration,
          previewPlayer: previewPlayer,
          mascot: widgetMascot,
          devotional: devotional,
        ),
      ),
    );
  }

  @override
  State<StoryShareSheet> createState() => _StoryShareSheetState();
}

class _StoryShareSheetState extends State<StoryShareSheet> {
  late StoryStyle _style = widget.devotional == null ? StoryStyle.dark : StoryStyle.devotional;
  List<String> _lyricLines = const [];
  ui.Image? _cover;
  bool _busy = false;
  bool _withAudio = false;
  bool _withMascot = true;
  Duration _start = Duration.zero;
  StoryPreviewPlayer? _preview;
  bool _previewing = false;
  bool _sawPlaying = false;
  bool _looping = false;
  Duration? _position;
  Timer? _seekDebounce;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<bool>? _playingSub;
  List<double>? _waveform;
  bool _waveformAsked = false;

  /// Duración leída del audio cuando ni el reproductor ni el catálogo la dan.
  Duration? _probedDuration;
  bool _probing = false, _probeFailed = false;

  /// Duración del canto: la del reproductor, la del catálogo (`lrc`) o la
  /// leída del audio.
  Duration? get _songDuration => widget.duration ?? Catalog.parseDuration(widget.song.lrc) ?? _probedDuration;

  /// Sin duración conocida, carga el audio en el reproductor de preescucha
  /// solo para leerla; mientras tanto la hoja lo dice.
  Future<void> _probeDuration() async {
    if (!_asVideo || _songDuration != null || _probing || _probeFailed) return;
    final source = widget.video!.previewSourceFor(widget.song);
    setState(() => _probing = true);
    Duration? d;
    try {
      if (source != null) d = await _player().load(source);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _probing = false;
      _probedDuration = d;
      _probeFailed = d == null;
    });
    if (d != null) {
      final max = _maxStart, wanted = widget.startAt;
      if (max != null && wanted != null) _start = Duration(milliseconds: wanted.inMilliseconds.clamp(0, max.inMilliseconds));
      _loadWaveform();
    }
  }

  Duration get _clip => widget.video?.clip ?? const Duration(seconds: 20);

  /// Último inicio posible para que quepa el fragmento entero; `null` si el
  /// canto no llega a un fragmento (o no se sabe cuánto dura).
  Duration? get _maxStart {
    final total = _songDuration;
    if (total == null || total <= _clip) return null;
    return total - _clip;
  }

  @override
  void initState() {
    super.initState();
    _loadLyrics();
    _loadCover();
    if (widget.video != null) _loadPrefs();
    final max = _maxStart;
    final wanted = widget.startAt;
    if (max != null && wanted != null) {
      _start = Duration(milliseconds: wanted.inMilliseconds.clamp(0, max.inMilliseconds));
    }
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _withAudio = prefs.getBool(kStoryWithAudio) ?? false;
      _withMascot = prefs.getBool(kStoryWithMascot) ?? true;
    });
    _probeDuration();
    _loadWaveform();
  }

  /// Pide una vez la forma de onda del canto cuando hay selector que mostrar;
  /// hasta que llega (o si no hay descarga) el selector usa barras planas.
  Future<void> _loadWaveform() async {
    if (!_asVideo || _maxStart == null || _waveformAsked) return;
    _waveformAsked = true;
    final values = await widget.video!.waveformFor(widget.song);
    if (mounted && values != null && values.isNotEmpty) setState(() => _waveform = values);
  }

  void _setWithMascot(bool value) {
    setState(() => _withMascot = value);
    SharedPreferences.getInstance().then((p) => p.setBool(kStoryWithMascot, value));
  }

  /// Hay mascota que ofrecer (la del widget, si no es «Sin mascota»).
  bool get _hasMascot => widget.mascot != null && widget.mascot != WidgetMascot.none;

  /// Mascota que va en el vídeo y en su vista previa; solo en modo vídeo.
  WidgetMascot? get _videoMascot => _asVideo && _hasMascot && _withMascot ? widget.mascot : null;

  void _setWithAudio(bool value) {
    if (!value) _stopPreview();
    setState(() => _withAudio = value);
    SharedPreferences.getInstance().then((p) => p.setBool(kStoryWithAudio, value));
    _probeDuration();
    _loadWaveform();
  }

  bool get _asVideo => widget.video != null && _withAudio;

  @override
  void dispose() {
    _seekDebounce?.cancel();
    _positionSub?.cancel();
    _playingSub?.cancel();
    _preview?.dispose();
    _cover?.dispose();
    super.dispose();
  }

  /// Mover la tira no corta la preescucha: el salto al nuevo inicio se
  /// agrupa (~150 ms) para no saturar al reproductor.
  void _setStart(Duration value) {
    setState(() => _start = value);
    if (!_previewing) return;
    _seekDebounce?.cancel();
    _seekDebounce = Timer(const Duration(milliseconds: 150), () => _preview?.seek(_start));
  }

  /// El primer arrastre arranca la preescucha para oír mientras se elige.
  void _onDragStart() {
    if (!_previewing && !_busy) _togglePreview();
  }

  /// Al soltar, salta ya al inicio elegido.
  void _onDragEnd() {
    _seekDebounce?.cancel();
    if (_previewing) _preview?.seek(_start);
  }

  StoryPreviewPlayer _player() {
    final existing = _preview;
    if (existing != null) return existing;
    final player = _preview = (widget.previewPlayer ?? JustAudioPreviewPlayer.new)();
    _positionSub = player.positionStream.listen(_onPosition);
    _playingSub = player.playingStream.listen((playing) {
      if (playing) {
        _sawPlaying = true;
      } else if (_sawPlaying && _previewing && mounted) {
        // Se detuvo por su cuenta (fin del archivo, error).
        setState(() => _previewing = false);
      }
    });
    return player;
  }

  /// Mueve el cursor y, al llegar al final del fragmento, vuelve a su inicio
  /// (bucle, como el selector de música de las historias).
  Future<void> _onPosition(Duration p) async {
    if (!mounted || !_previewing) return;
    setState(() => _position = p);
    if (p >= _start + _clip && !_looping) {
      _looping = true;
      try {
        await _preview?.seek(_start);
      } finally {
        _looping = false;
      }
    }
  }

  /// Reproduce el fragmento elegido en bucle con un reproductor propio, o lo
  /// pausa si ya suena.
  Future<void> _togglePreview() async {
    if (_previewing) return _stopPreview();
    final source = widget.video?.previewSourceFor(widget.song);
    if (source == null) return;
    final player = _player();
    _sawPlaying = false;
    setState(() => _previewing = true);
    try {
      await player.play(source, _start);
    } catch (e) {
      debugPrint('StoryShareSheet: preescucha ($e)');
      if (mounted) setState(() => _previewing = false);
    }
  }

  void _stopPreview() {
    _seekDebounce?.cancel();
    if (!_previewing) return;
    _preview?.stop();
    if (mounted) {
      setState(() {
        _previewing = false;
        _position = null;
      });
    }
  }

  /// La de la vista previa, con «Al azar» ya resuelta como en el vídeo.
  WidgetMascot? get _previewMascot {
    final m = _videoMascot;
    return m == null ? null : StoryVideoService.resolveMascot(m, widget.song);
  }

  Future<void> _loadLyrics() async {
    final id = '${widget.song.songid ?? ''}';
    if (id.isEmpty) return;
    try {
      final data = await widget.lyricsCache.read(id);
      if (data == null) return;
      final lines = parseLyrics('${data['first_annotation']}')
          .where((b) => !b.isHeading)
          .expand((b) => b.lines)
          .where((l) => l.trim().isNotEmpty)
          .take(StoryCard.maxLyricLines)
          .toList();
      if (mounted) setState(() => _lyricLines = lines);
    } catch (_) {
      // Sin letra el chip «Con letra» simplemente no aparece.
    }
  }

  Future<void> _loadCover() async {
    final image = await widget.service.loadCover(widget.song);
    if (!mounted) {
      image?.dispose();
      return;
    }
    setState(() => _cover = image);
  }

  Future<void> _share() async {
    _stopPreview();
    setState(() => _busy = true);
    try {
      if (_asVideo) {
        await _shareVideo();
      } else {
        await _shareImage();
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      debugPrint('StoryShareSheet: $e');
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('No se pudo crear el estado')));
    }
  }

  Future<void> _shareImage() =>
      widget.service.share(widget.song, _style, lyricLines: _lyricLines, devotional: widget.devotional);

  /// Vídeo con audio; si no se puede crear, avisa y comparte la imagen.
  Future<void> _shareVideo() async {
    try {
      await widget.video!
          .share(widget.song, _style,
              lyricLines: _lyricLines,
              withAudio: true,
              start: _start,
              mascot: _videoMascot,
              devotional: widget.devotional);
    } on StoryVideoUnavailable catch (e) {
      debugPrint('StoryShareSheet: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('No se pudo crear el vídeo; se comparte la imagen')));
      }
      await _shareImage();
    }
  }

  /// Tira con la forma de onda y marco fijo de [_clip]; suena mientras se
  /// arrastra.
  Widget _fragmentPicker() => StoryFragmentPicker(
        total: _songDuration!,
        clip: _clip,
        start: _start,
        position: _previewing ? _position : null,
        waveform: _waveform,
        enabled: !_busy,
        playing: _previewing,
        onStartChanged: _setStart,
        onDragStart: _onDragStart,
        onDragEnd: _onDragEnd,
        onTogglePlay: _togglePreview,
      );

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    final styles = [
      if (widget.devotional != null) StoryStyle.devotional,
      StoryStyle.dark,
      StoryStyle.light,
      if (_lyricLines.isNotEmpty) StoryStyle.lyrics,
    ];
    // Mensajero propio: el SnackBar de error se ve encima de la hoja y no
    // debajo de la barrera del modal.
    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
            child: Column(children: [
              Container(
                  width: 36, height: 4, decoration: BoxDecoration(color: muted, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 14),
              const Text('Compartir como estado', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Imagen para Instagram, Facebook o WhatsApp', style: TextStyle(fontSize: 13, color: muted)),
              const SizedBox(height: 16),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 9 / 16,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: FittedBox(
                        child: StoryCard(
                          song: widget.song,
                          style: _style,
                          cover: _cover,
                          lyricLines: _lyricLines,
                          mascot: _previewMascot,
                          devotional: widget.devotional,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
                for (final s in styles)
                  ChoiceChip(
                    label: Text(s.label),
                    selected: _style == s,
                    onSelected: _busy ? null : (_) => setState(() => _style = s),
                  ),
              ]),
              if (widget.video != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Con el audio (20 s)'),
                  subtitle: const Text('Vídeo para historias con sonido'),
                  value: _withAudio,
                  onChanged: _busy ? null : _setWithAudio,
                ),
              if (_asVideo && _maxStart != null) _fragmentPicker(),
              if (_asVideo && _probing)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 10),
                    Text('Leyendo la duración del canto…',
                        style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
                  ]),
                ),
              if (_asVideo && _probeFailed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text('No se pudo leer la duración: irán los primeros 20 s',
                      style: TextStyle(fontSize: 12, color: AppPalette.mutedOf(context))),
                ),
              if (_asVideo && _hasMascot)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Con la mascota'),
                  subtitle: Text(widget.mascot!.label),
                  value: _withMascot,
                  onChanged: _busy ? null : _setWithMascot,
                ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _share,
                  icon: _busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.ios_share_rounded),
                  label: Text(_busy && _asVideo ? 'Creando vídeo…' : 'Compartir estado'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
