import 'dart:math' as math;
import 'dart:ui' as ui;

import 'dart:async';

import 'package:church_of_christ/model/catalog.dart';
import 'package:church_of_christ/model/download_model.dart';
import 'package:church_of_christ/model/lyrics_cache.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/model/widget_settings_model.dart';
import 'package:church_of_christ/service/story_preview_player.dart';
import 'package:church_of_christ/service/story_share_service.dart';
import 'package:church_of_christ/service/story_video_service.dart';
import 'package:church_of_christ/ui/widgets/lyrics_card.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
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
/// activo deja elegir qué fragmento de 20 s se usa y preescucharlo, y con una
/// [mascot] del widget ofrece «Con la mascota».
class StoryShareSheet extends StatefulWidget {
  const StoryShareSheet({
    super.key,
    required this.song,
    required this.service,
    required this.lyricsCache,
    this.video,
    this.startAt,
    this.previewPlayer,
    this.mascot,
  });

  final Song song;
  final StoryShareService service;
  final LyricsCache lyricsCache;

  /// Servicio de vídeo; `null` cuando la plataforma no puede crearlo.
  final StoryVideoService? video;

  /// Punto inicial propuesto para el fragmento (p. ej. la posición del
  /// reproductor); se recorta al rango válido.
  final Duration? startAt;

  /// Fábrica del reproductor de preescucha; se crea solo al pulsar «Escuchar».
  final StoryPreviewPlayer Function()? previewPlayer;

  /// Mascota del widget de inicio; `null` o [WidgetMascot.none] no ofrecen
  /// el interruptor.
  final WidgetMascot? mascot;

  static Future<void> show(BuildContext context, Song song,
      {StoryShareService? service,
      LyricsCache? lyricsCache,
      StoryVideoService? video,
      bool? videoSupported,
      Duration? startAt,
      StoryPreviewPlayer Function()? previewPlayer,
      WidgetMascot? mascot}) {
    final cache = lyricsCache ?? _appLyricsCache(context);
    final widgetMascot = mascot ?? _widgetMascot(context);
    final images = service ?? StoryShareService();
    final videoService = video ?? StoryVideoService(images: images, localAudio: _localAudio(context));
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
          previewPlayer: previewPlayer,
          mascot: widgetMascot,
        ),
      ),
    );
  }

  /// La mascota elegida para el widget; sin proveedor (tests, iOS), ninguna.
  static WidgetMascot? _widgetMascot(BuildContext context) {
    try {
      return context.read<WidgetSettingsModel>().mascot;
    } on ProviderNotFoundException {
      return null;
    }
  }

  /// La misma caché de letras que usa el reproductor; sin proveedor (tests)
  /// una propia sobre el mismo archivo.
  static LyricsCache _appLyricsCache(BuildContext context) {
    try {
      return context.read<LyricsRepository>().cache;
    } on ProviderNotFoundException {
      return LyricsCache();
    }
  }

  /// Ruta de la descarga del canto, si la hay; sin proveedor (tests), ninguna.
  static String? Function(Song) _localAudio(BuildContext context) {
    try {
      return context.read<DownloadModel>().localPathFor;
    } on ProviderNotFoundException {
      return (_) => null;
    }
  }

  @override
  State<StoryShareSheet> createState() => _StoryShareSheetState();
}

class _StoryShareSheetState extends State<StoryShareSheet> {
  StoryStyle _style = StoryStyle.dark;
  List<String> _lyricLines = const [];
  ui.Image? _cover;
  bool _busy = false;
  bool _withAudio = false;
  bool _withMascot = true;
  Duration _start = Duration.zero;
  StoryPreviewPlayer? _preview;
  bool _previewing = false;
  Timer? _previewTimer;

  /// Duración del canto según el catálogo (`lrc` guarda la duración).
  Duration? get _songDuration => Catalog.parseDuration(widget.song.lrc);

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
    setState(() => _withAudio = value);
    SharedPreferences.getInstance().then((p) => p.setBool(kStoryWithAudio, value));
  }

  bool get _asVideo => widget.video != null && _withAudio;

  @override
  void dispose() {
    _previewTimer?.cancel();
    _preview?.dispose();
    _cover?.dispose();
    super.dispose();
  }

  void _setStart(double seconds) {
    _stopPreview();
    setState(() => _start = Duration(seconds: seconds.round()));
  }

  /// Reproduce el fragmento elegido con un reproductor propio; se detiene
  /// solo al acabar el fragmento.
  Future<void> _togglePreview() async {
    if (_previewing) return _stopPreview();
    final source = widget.video?.previewSourceFor(widget.song);
    if (source == null) return;
    final player = _preview ??= (widget.previewPlayer ?? JustAudioPreviewPlayer.new)();
    setState(() => _previewing = true);
    try {
      await player.play(source, _start);
    } catch (e) {
      debugPrint('StoryShareSheet: preescucha ($e)');
      if (mounted) setState(() => _previewing = false);
      return;
    }
    _previewTimer?.cancel();
    _previewTimer = Timer(_clip, _stopPreview);
  }

  void _stopPreview() {
    _previewTimer?.cancel();
    _previewTimer = null;
    if (!_previewing) return;
    _preview?.stop();
    if (mounted) setState(() => _previewing = false);
  }

  /// La de la vista previa, con «Al azar» ya resuelta como en el vídeo.
  WidgetMascot? get _previewMascot {
    final m = _videoMascot;
    return m == null ? null : StoryVideoService.resolveMascot(m, widget.song);
  }

  static String _mmss(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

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
        await widget.service.share(widget.song, _style, lyricLines: _lyricLines);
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

  /// Vídeo con audio; si no se puede crear, avisa y comparte la imagen.
  Future<void> _shareVideo() async {
    try {
      await widget.video!
          .share(widget.song, _style,
              lyricLines: _lyricLines, withAudio: true, start: _start, mascot: _videoMascot);
    } on StoryVideoUnavailable catch (e) {
      debugPrint('StoryShareSheet: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(const SnackBar(content: Text('No se pudo crear el vídeo; se comparte la imagen')));
      }
      await widget.service.share(widget.song, _style, lyricLines: _lyricLines);
    }
  }

  /// Deslizador de ventana fija de [_clip] sobre el canto y botón de
  /// preescucha.
  Widget _fragmentRow(Color muted) {
    final max = _maxStart!;
    return Row(children: [
      IconButton(
        tooltip: _previewing ? 'Detener' : 'Escuchar fragmento',
        onPressed: _busy ? null : _togglePreview,
        icon: Icon(_previewing ? Icons.stop_circle_outlined : Icons.play_circle_outline_rounded),
      ),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('Fragmento: ${_mmss(_start)} – ${_mmss(_start + _clip)}', style: TextStyle(fontSize: 13, color: muted)),
          Slider(
            value: _start.inSeconds.toDouble().clamp(0, max.inSeconds.toDouble()),
            max: max.inSeconds.toDouble(),
            onChanged: _busy ? null : _setStart,
          ),
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final muted = AppPalette.mutedOf(context);
    final styles = StoryStyle.values.where((s) => s != StoryStyle.lyrics || _lyricLines.isNotEmpty);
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
              if (_asVideo && _maxStart != null) _fragmentRow(muted),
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
