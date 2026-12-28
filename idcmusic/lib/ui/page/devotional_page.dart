import 'package:church_of_christ/utils/adaptive.dart';
import 'dart:async';

import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/model/home_model.dart';
import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/ui/page/saved_messages_page.dart';
import 'package:church_of_christ/ui/page/song_list_page.dart';
import 'package:church_of_christ/ui/widgets/cover_art.dart';
import 'package:church_of_christ/ui/widgets/story_card.dart';
import 'package:church_of_christ/ui/widgets/story_share_sheet.dart';
import 'package:church_of_christ/utils/daily_messages.dart';
import 'package:church_of_christ/utils/devotionals.dart';
import 'package:church_of_christ/utils/functions.dart';
import 'package:church_of_christ/utils/haptics.dart';
import 'package:church_of_christ/utils/palette.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

const _weekdays = ['LUNES', 'MARTES', 'MIÉRCOLES', 'JUEVES', 'VIERNES', 'SÁBADO', 'DOMINGO'];
const _months = ['ENE', 'FEB', 'MAR', 'ABR', 'MAY', 'JUN', 'JUL', 'AGO', 'SEP', 'OCT', 'NOV', 'DIC'];

/// Texto sobre el degradado, igual en tema claro y oscuro (el fondo ahí
/// siempre es oscuro).
const _onHero = Color(0xFFFFF8F0);

/// Días que muestra la tira: hoy y los seis anteriores.
const _stripDays = 7;

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// «25 DIC».
String _shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// Tope de [primeraFrase], elipsis incluida.
const _maxSentence = 140;

/// Primera frase de [reflection] (hasta el primer punto), recortada entre
/// palabras si pasa de 140 caracteres; vacía si no hay reflexión.
String primeraFrase(String? reflection) {
  final text = (reflection ?? '').trim();
  final dot = text.indexOf('.');
  final sentence = dot < 0 ? text : text.substring(0, dot + 1);
  if (sentence.length <= _maxSentence) return sentence;
  final cut = sentence.substring(0, _maxSentence - 1);
  final space = cut.lastIndexOf(' ');
  return '${space > 0 ? cut.substring(0, space) : cut}…';
}

/// Vista del devocional de un día: versículo, canto, reflexión y oración.
class DevotionalPage extends StatefulWidget {
  /// Día a mostrar (por defecto hoy); uno futuro se trata como hoy.
  final DateTime? day;

  /// «Hoy» de la tira; fijo en tests.
  final DateTime? today;

  /// Reloj del que sale «hoy» si no se fija [today]; por defecto
  /// [DateTime.now].
  final DateTime Function()? clock;

  /// Cómo reproducir el canto; por defecto abre el reproductor.
  final void Function(BuildContext context, Song song)? onPlay;

  /// Cómo compartir el devocional como estado; por defecto abre
  /// [StoryShareSheet].
  final void Function(BuildContext context, Song song, DevotionalText devotional)? onShareStory;

  const DevotionalPage({super.key, this.day, this.today, this.clock, this.onPlay, this.onShareStory});

  static Future<void> open(BuildContext context, {DateTime? day}) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => DevotionalPage(day: day)));

  @override
  State<DevotionalPage> createState() => _DevotionalPageState();
}

class _DevotionalPageState extends State<DevotionalPage> with WidgetsBindingObserver {
  late DateTime _today = _dateOnly(_now());
  late DateTime _day = _initialDay();
  Timer? _midnight;

  DateTime _now() => widget.today ?? (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshToday(follow: true);
  }

  /// Con la página a la vista, el día nuevo aparece en la tira a medianoche.
  void _scheduleMidnight() {
    _midnight?.cancel();
    if (widget.today != null) return;
    final now = _now();
    _midnight = Timer(DateTime(now.year, now.month, now.day + 1).difference(now), _refreshToday);
  }

  /// Recalcula «hoy». Con [follow], quien estaba en el devocional de hoy pasa
  /// al del día nuevo; sin él no se cambia el texto a mitad de lectura.
  void _refreshToday({bool follow = false}) {
    _scheduleMidnight();
    final today = _dateOnly(_now());
    if (today == _today) return;
    setState(() {
      if (follow && _day == _today || _day.isAfter(today)) _day = today;
      _today = today;
    });
  }

  DateTime _initialDay() {
    final d = _dateOnly(widget.day ?? _today);
    return d.isAfter(_today) ? _today : d;
  }

  void _shareStory(DailyMessage message, Song song) {
    final text = DevotionalText(message.text, message.source, primeraFrase(message.devotional.reflection),
        date: _shortDate(_day));
    final share = widget.onShareStory;
    if (share != null) return share(context, song, text);
    StoryShareSheet.show(context, song, devotional: text);
  }

  @override
  Widget build(BuildContext context) {
    // El canto aparece cuando el catálogo termina de cargar.
    context.watch<HomeModel?>();
    final model = context.watch<DailyMessageModel?>();
    final ready = model != null && model.isLoaded;
    final dark = AppPalette.isDark(context);
    final background = dark ? AppPalette.bg : AppPalette.bgLight;
    if (!ready) {
      return Scaffold(
        backgroundColor: background,
        appBar: AppBar(title: const Text('Devocional')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final message = model.messageOf(_day);
    final song = model.songOf(_day);
    final colors = song == null
        ? [AppPalette.brandSwatch.shade900, AppPalette.surface2]
        : CoverArt.colorsFor(song.songid, song.title ?? '');
    // Velo oscuro: algunos colores de portada no dan contraste con el blanco.
    final top = Color.lerp(colors.first, Colors.black, 0.35)!;
    final bottom = Color.lerp(colors.last, Colors.black, 0.15)!;
    final devotional = message.devotional;

    return Scaffold(
      backgroundColor: background,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        iconTheme: const IconThemeData(color: _onHero),
        actionsIconTheme: const IconThemeData(color: _onHero),
        title: const Text('Devocional', style: TextStyle(color: _onHero)),
        actions: [
          IconButton(
            tooltip: 'Mis devocionales',
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: () => SavedMessagesPage.open(context),
          ),
        ],
      ),
      body: Builder(
        builder: (context) => Column(
          children: [
            // Fondo de la barra: el texto que se desliza no pasa por debajo.
            Container(height: MediaQuery.paddingOf(context).top, color: top),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                            colors: [top, bottom], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                      ),
                      child: ReadableWidth(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _DayStrip(
                            today: _today,
                            selected: _day,
                            onSelected: (d) {
                              Haptics.select();
                              setState(() => _day = d);
                            },
                          ),
                          _Hero(
                            day: _day,
                            message: message,
                            song: song,
                            saved: model.isSaved(message, _day),
                            onPlay: song == null
                                ? null
                                : () => widget.onPlay != null
                                    ? widget.onPlay!(context, song)
                                    : SongListPage.play(context, [song]),
                            onShare: () => Utils.shareTextWithImage(shareTextFor(message, song), song?.pic),
                            onShareStory: song == null || !AppFeatures.storyShare ? null : () => _shareStory(message, song),
                            onSave: () {
                              Haptics.select();
                              model.toggleSaved(message, _day, song: song);
                            },
                          ),
                        ],
                      )),
                    ),
                    Container(
                      height: 48,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                            colors: [bottom, background], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                      ),
                    ),
                    ReadableWidth(child: _Reflection(devotional: devotional)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayStrip extends StatelessWidget {
  final DateTime today;
  final DateTime selected;
  final ValueChanged<DateTime> onSelected;

  const _DayStrip({required this.today, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          for (var i = _stripDays - 1; i >= 0; i--)
            Expanded(child: _chip(DateTime(today.year, today.month, today.day - i))),
        ],
      ),
    );
  }

  Widget _chip(DateTime day) {
    final active = day == selected;
    final color = active ? AppPalette.textLight : _onHero;
    final weekday = _weekdays[day.weekday - 1].substring(0, 3);
    final date = '${day.day.toString().padLeft(2, '0')}/${day.month.toString().padLeft(2, '0')}';
    return Padding(
      key: ValueKey('day-${dayKey(day)}'),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Semantics(
        button: true,
        selected: active,
        child: Material(
          color: active ? _onHero : Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onSelected(day),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(weekday, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color)),
                  ),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(date, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final DateTime day;
  final DailyMessage message;
  final Song? song;
  final bool saved;
  final VoidCallback? onPlay;
  final VoidCallback onShare;

  /// `null` sin canto o en web: el botón no aparece.
  final VoidCallback? onShareStory;
  final VoidCallback onSave;

  const _Hero({
    required this.day,
    required this.message,
    required this.song,
    required this.saved,
    required this.onPlay,
    required this.onShare,
    required this.onShareStory,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final soft = _onHero.withValues(alpha: 0.85);
    final size = message.text.length < 80 ? 30.0 : (message.text.length < 130 ? 28.0 : 26.0);
    final song = this.song;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      child: Column(
        children: [
          Text('${_weekdays[day.weekday - 1]} · ${_shortDate(day)}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 2, color: soft)),
          const SizedBox(height: 18),
          Text(message.text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: size, height: 1.3, fontWeight: FontWeight.w700, color: _onHero)),
          const SizedBox(height: 14),
          Text(message.isVerse ? message.source.toUpperCase() : '— ${message.source.toUpperCase()}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 3, color: soft)),
          if (song != null) ...[
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CoverArt(imageUrl: song.pic, label: song.title ?? '', seed: song.songid, size: 48, radius: 10),
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(song.title ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _onHero)),
                      Text(song.author ?? '',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: soft)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _onHero,
                foregroundColor: AppPalette.textLight,
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              ),
              onPressed: onPlay,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Escuchar ahora'),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Compartir mensaje',
                color: _onHero,
                iconSize: 28,
                icon: const Icon(Icons.share_outlined),
                onPressed: onShare,
              ),
              if (onShareStory != null) ...[
                const SizedBox(width: 24),
                IconButton(
                  tooltip: 'Como estado',
                  color: _onHero,
                  iconSize: 28,
                  icon: const Icon(Icons.smartphone_outlined),
                  onPressed: onShareStory,
                ),
              ],
              const SizedBox(width: 24),
              IconButton(
                tooltip: saved ? 'Quitar de guardados' : 'Guardar devocional',
                color: _onHero,
                iconSize: 28,
                icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
                onPressed: onSave,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Reflection extends StatelessWidget {
  final Devotional devotional;
  const _Reflection({required this.devotional});

  @override
  Widget build(BuildContext context) {
    final text = AppPalette.isDark(context) ? AppPalette.text : AppPalette.textLight;
    final label = TextStyle(
        fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 2, color: AppPalette.mutedOf(context));
    final body = TextStyle(fontSize: 17, height: 1.55, color: text);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('REFLEXIÓN', style: label),
          const SizedBox(height: 10),
          Text(devotional.reflection, style: body),
          if (devotional.prayer.isNotEmpty) ...[
            const SizedBox(height: 26),
            Text('PARA ORAR', style: label),
            const SizedBox(height: 10),
            Text(devotional.prayer, style: body.copyWith(fontStyle: FontStyle.italic)),
          ],
        ],
      ),
    );
  }
}
