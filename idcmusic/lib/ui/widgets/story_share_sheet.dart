import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/service/story_preview_player.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/service/story_video_service.dart';
import 'package:church_of_christ/ui/widgets/glass_sheet.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/story_playback_pause.dart';
import 'package:church_of_christ/ui/widgets/story_scroll_fill.dart';
import 'package:church_of_christ/ui/widgets/story_share_deps.dart';
import 'package:church_of_christ/ui/widgets/story_fragment_picker.dart';
import 'package:church_of_christ/ui/widgets/story_lyric_blocks.dart';
import 'package:church_of_christ/ui/widgets/story_share_options.dart';
import 'package:church_of_christ/ui/widgets/story_video_options.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'package:church_of_christ/ui/widgets/story_video_options.dart' show kStoryWithMascot;

/// Preferencia con la última posición del interruptor «Con el audio».
const kStoryWithAudio = 'story_with_audio';

/// Hoja «Compartir como estado»: vista previa de la tarjeta, elección de
/// estilo y botón para mandarla a la hoja del sistema.
///
/// Es la única pieza que conecta la UI con [StoryShareService] y
/// [StoryVideoService]: lee la letra guardada una vez al abrir y pasa al
/// servicio el canto y el estilo. Con [video] (Android e iOS) ofrece «Con el
/// audio», y si el vídeo no se puede crear comparte la imagen. Con el audio
/// activo deja elegir qué fragmento de 20 s se usa sobre la forma de onda
/// mientras suena en bucle, el movimiento de la portada y, con ajustes del
/// widget ([mascot]), «Con la mascota»: cuál y en qué esquina. «Con letra»
/// deja elegir el bloque de la letra.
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
    this.scrollController,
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

  /// Mascota del widget de inicio; `null` (sin ajustes del widget) no ofrece
  /// el interruptor y [WidgetMascot.none] lo ofrece apagado.
  final WidgetMascot? mascot;

  /// Texto del devocional; con él la hoja ofrece esa plantilla y abre en ella.
  final DevotionalText? devotional;

  /// Controlador de la hoja arrastrable que la contiene.
  final ScrollController? scrollController;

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
    return showGlassSheet<void>(
      context,
      classicRadius: 20,
      // Hoja arrastrable: el contenido desplazable comparte el gesto con la
      // hoja, así tirar hacia abajo la cierra aunque la vista previa sea alta.
      builder: (context) => LayoutBuilder(builder: (_, box) {
        // Alto de la hoja entera, y el del contenido sin el tirador (20) ni la
        // barra del sistema, que pone la pieza común. Se mide aquí para que
        // siga a la pantalla al girarla con la hoja abierta.
        final sheet = math.min(MediaQuery.sizeOf(context).height * 0.88, 680.0);
        final content = sheet - 20 - MediaQueryData.fromView(View.of(context)).padding.bottom;
        final fraction = math.min(content / box.maxHeight, 1.0);
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: fraction,
          maxChildSize: fraction,
          minChildSize: fraction * 0.6,
          builder: (_, controller) => StoryShareSheet(
            song: song,
            service: images,
            lyricsCache: cache,
            video: withVideo ? videoService : null,
            startAt: startAt,
            duration: duration,
            previewPlayer: previewPlayer,
            mascot: widgetMascot,
            devotional: devotional,
            scrollController: controller,
          ),
        );
      }),
    );
  }

  @override
  State<StoryShareSheet> createState() => _StoryShareSheetState();
}

class _StoryShareSheetState extends State<StoryShareSheet> {
  late StoryStyle _style = widget.devotional == null ? StoryStyle.dark : StoryStyle.devotional;
  List<List<String>> _lyricBlocks = const [];
  int _block = 0;
  List<String> get _lyricLines => _lyricBlocks.isEmpty ? const [] : _lyricBlocks[_block];
  ui.Image? _cover;
  bool _busy = false;
  bool _withAudio = false;
  StoryVideoChoices _choices = const StoryVideoChoices();
  Duration _start = Duration.zero;
  late final StoryPlaybackPause _playback;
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
    _playback = StoryPlaybackPause(context);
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
    final choices = await StoryVideoChoices.load(widget.mascot, widget.song);
    if (!mounted) return;
    setState(() {
      _withAudio = prefs.getBool(kStoryWithAudio) ?? false;
      _choices = choices;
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

  /// Mascota que va en el vídeo y en su vista previa (ya concreta, nunca «Al
  /// azar»); solo en modo vídeo.
  WidgetMascot? get _videoMascot => _asVideo ? _choices.videoMascot : null;

  void _setChoices(StoryVideoChoices c) => setState(() => _choices = c);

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
    _playback.release(); // después de callar la preescucha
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

  Future<void> _loadLyrics() async {
    final id = '${widget.song.songid ?? ''}';
    if (id.isEmpty) return;
    try {
      final data = await widget.lyricsCache.read(id);
      if (data == null) return;
      final blocks = storyLyricBlocks('${data['first_annotation']}');
      if (mounted) setState(() => _lyricBlocks = blocks);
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
    // Dos toques en el mismo fotograma llegan antes de desactivar el botón.
    if (_busy) return;
    _stopPreview();
    setState(() => _busy = true);
    try {
      if (_asVideo) {
        await _shareVideo();
      } else {
        await _shareImage();
      }
      _playback.keepPaused();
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
      await widget.video!.share(widget.song, _style,
          lyricLines: _lyricLines,
          withAudio: true,
          start: _start,
          mascot: _videoMascot,
          mascotCorner: _choices.corner,
          coverMotion: _choices.motion,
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
    // Mensajero propio: el SnackBar de error se ve encima de la hoja y no
    // debajo de la barrera del modal.
    return ScaffoldMessenger(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(children: [
              const StorySheetHeader(),
              const SizedBox(height: 12),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => StoryScrollFill(
                    controller: widget.scrollController,
                    top: StoryStylePicker(
                      song: widget.song,
                      style: _style,
                      onChanged: _busy ? null : (s) => setState(() => _style = s),
                      cover: _cover,
                      lyricLines: _lyricLines,
                      choices: _asVideo ? _choices : null,
                      onChoicesChanged: _busy ? null : _setChoices,
                      devotional: widget.devotional,
                      viewport: box.maxHeight,
                    ),
                    bottom: Column(mainAxisSize: MainAxisSize.min, children: [
                      if (_style == StoryStyle.lyrics)
                        StoryLyricBlockPicker(
                            index: _block,
                            count: _lyricBlocks.length,
                            enabled: !_busy,
                            onChanged: (i) => setState(() => _block = i)),
                      if (widget.video != null)
                        StoryAudioOptions(
                          enabled: !_busy,
                          withAudio: _withAudio,
                          onAudioChanged: _setWithAudio,
                          fragmentPicker: _asVideo && _maxStart != null ? _fragmentPicker() : null,
                          probing: _probing,
                          probeFailed: _probeFailed,
                          choices: _choices,
                          onChoicesChanged: _setChoices,
                          pickCorner: _style.mascotMovable,
                        ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48), shape: const StadiumBorder()),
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
