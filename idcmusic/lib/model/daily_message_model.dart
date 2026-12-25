import 'dart:convert';
import 'dart:math';

import 'package:church_of_christ/model/song_model.dart';
import 'package:church_of_christ/service/deep_link_service.dart';
import 'package:church_of_christ/service/widget_bridge.dart';
import 'package:church_of_christ/service/widget_cover_store.dart';
import 'package:church_of_christ/utils/daily_messages.dart';
import 'package:church_of_christ/utils/devotionals.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kDailyMessageEnabled = 'kDailyMessageEnabled';
const kDailyMessageNotify = 'kDailyMessageNotify';
const kDailyMessageHour = 'kDailyMessageHour';
const kDailyMessageMinute = 'kDailyMessageMinute';
const kSavedMessages = 'kSavedMessages';

/// Días que se dejan programados por adelantado (ver [DailyMessageModel.reschedule]).
const kDailyNotificationDays = 7;

// ── Funciones puras ─────────────────────────────────────────────────────

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// En UTC: con horario de verano hay días locales de 23 h e `inDays` trunca.
int _dayOfYear(DateTime d) => DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(d.year)).inDays + 1;

int _daySeed(DateTime d) => d.year * 1000 + _dayOfYear(d);

/// `yyyy-MM-dd` del día (payload de la notificación y fecha de guardado).
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? parseDayKey(String? s) {
  final d = DateTime.tryParse(s ?? '');
  return d == null ? null : _dateOnly(d);
}

/// Orden de los mensajes del año: una permutación fija por año, para que no se
/// repita ninguno hasta agotar la lista.
List<int> _orderFor(int year, int n) => List<int>.generate(n, (i) => i)..shuffle(Random(year));

int _rawIndex(DateTime day, int n) => _orderFor(day.year, n)[(_dayOfYear(day) - 1) % n];

/// Índice del mensaje de [day] en una lista de [n] mensajes. Determinista por
/// día; dos días seguidos nunca dan el mismo (en el cambio de año se evita
/// repetir el del 31 de diciembre).
int messageIndexFor(DateTime day, int n) {
  if (n <= 1) return 0;
  final idx = _rawIndex(day, n);
  if (_dayOfYear(day) == 1) {
    final prev = _rawIndex(DateTime(day.year - 1, 12, 31), n);
    if (idx == prev) return _orderFor(day.year, n)[n ~/ 2];
  }
  return idx;
}

DailyMessage messageFor(DateTime day, {List<DailyMessage> messages = kDailyMessages}) =>
    messages[messageIndexFor(day, messages.length)];

/// Minúsculas y sin acentos, para comparar palabras clave.
String normalizeText(String s) {
  const from = 'áàäâéèëêíìïîóòöôúùüûñ';
  const to = 'aaaaeeeeiiiioooouuuun';
  final lower = s.toLowerCase();
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    final i = from.indexOf(ch);
    b.write(i < 0 ? ch : to[i]);
  }
  return b.toString();
}

Iterable<String> _words(Song s) => normalizeText([
      s.title ?? '',
      '${s.name_collection ?? ''}',
      for (final t in s.tags) '${t.name_tag ?? ''}',
    ].join(' '))
        .split(RegExp(r'[^a-z0-9]+'))
        .where((w) => w.isNotEmpty);

bool _matches(Song s, List<String> keywords) {
  final words = _words(s).toList();
  for (final raw in keywords) {
    final k = normalizeText(raw);
    if (k.isEmpty) continue;
    if (words.any((w) => w == k || (k.length >= 4 && w.startsWith(k)))) return true;
  }
  return false;
}

/// Canción sugerida para [message] en [day]: la primera del catálogo entre las
/// curadas en su devocional; si no hay, una cuyo título, álbum o temas
/// contengan alguna palabra clave del mensaje o del devocional; si tampoco, una
/// cualquiera. La elección es estable durante el día. `null` si el catálogo
/// está vacío. [devotional] es por defecto el de [message].
Song? songFor(DailyMessage message, List<Song> catalog, DateTime day, {Devotional? devotional}) {
  final pool = catalog.where((s) => s.songid != null).toList();
  if (pool.isEmpty) return null;
  final dev = devotional ?? message.devotional;
  for (final id in dev?.songIds ?? const <int>[]) {
    for (final s in pool) {
      if ('${s.songid}' == '$id') return s;
    }
  }
  final keywords = [...message.keywords, ...?dev?.keywords];
  final matches = pool.where((s) => _matches(s, keywords)).toList();
  final from = matches.isNotEmpty ? matches : pool;
  return from[Random(_daySeed(day)).nextInt(from.length)];
}

/// Texto para compartir el mensaje con su canción (enlace `/s/<songid>`).
String shareTextFor(DailyMessage message, Song? song) {
  final quote = '«${message.text}» — ${message.source}';
  if (song == null) return '$quote\n\nAcaplayer: a capela, para la gloria de Dios';
  final link = DeepLinks.shareUri(song);
  final artist = (song.author ?? '').trim();
  final who = artist.isEmpty ? '' : ' de $artist';
  return '$quote\nEscúchalo en Acaplayer: ${song.title ?? ''}$who'
      '${link == null ? '' : '\n$link'}';
}

// ── Mensajes guardados ──────────────────────────────────────────────────

class SavedMessage {
  final String text;
  final String source;

  /// Día del mensaje (`yyyy-MM-dd`).
  final String day;
  final DateTime savedAt;

  /// Canción sugerida ese día, si la había.
  final String? songId;

  const SavedMessage({required this.text, required this.source, required this.day, required this.savedAt, this.songId});

  String get key => '$day|$text';

  Map<String, dynamic> toJson() =>
      {'text': text, 'source': source, 'day': day, 'savedAt': savedAt.toIso8601String(), 'songId': songId};

  static SavedMessage? fromJson(Map<String, dynamic> m) {
    final text = m['text'];
    final day = m['day'];
    if (text is! String || text.isEmpty || day is! String) return null;
    return SavedMessage(
      text: text,
      source: '${m['source'] ?? ''}',
      day: day,
      savedAt: DateTime.tryParse('${m['savedAt']}') ?? DateTime.now(),
      songId: m['songId'] == null ? null : '${m['songId']}',
    );
  }

  DailyMessage get asMessage => DailyMessage(text, source, const []);
}

// ── Widget de inicio ────────────────────────────────────────────────────

/// Un día del widget de inicio: mensaje, cita y canción sugerida.
class WidgetDailyEntry {
  /// `yyyy-MM-dd` (ver [dayKey]); el widget elige la entrada de hoy.
  final String day;
  final String text;
  final String source;
  final String? songId;
  final String? songTitle;

  /// Portada de la canción en la red; solo sirve para resolver [coverPath].
  final String? coverUrl;

  /// Portada ya descargada (ruta local) o `null`.
  final String? coverPath;

  const WidgetDailyEntry({
    required this.day,
    required this.text,
    required this.source,
    this.songId,
    this.songTitle,
    this.coverUrl,
    this.coverPath,
  });

  WidgetDailyEntry withCover(String? path) => WidgetDailyEntry(
      day: day, text: text, source: source, songId: songId, songTitle: songTitle, coverUrl: coverUrl, coverPath: path);

  Map<String, dynamic> toJson() =>
      {'day': day, 'text': text, 'source': source, 'songId': songId, 'songTitle': songTitle, 'coverPath': coverPath};
}

// ── Notificación diaria ─────────────────────────────────────────────────

class ScheduledDaily {
  final int id;
  final DateTime at;
  final String title;
  final String body;
  final String payload;
  const ScheduledDaily({required this.id, required this.at, required this.title, required this.body, required this.payload});
}

/// Interfaz del plugin de notificaciones locales (falso en tests).
abstract class DailyNotifier {
  /// Prepara el plugin; [onTap] recibe el payload al tocar una notificación
  /// con la app abierta o en segundo plano.
  Future<void> init(void Function(String? payload) onTap);

  /// Payload de la notificación que abrió la app en frío, si la hubo.
  Future<String?> launchPayload();

  Future<void> schedule(List<ScheduledDaily> items);

  Future<void> cancel(Iterable<int> ids);
}

const kDailyNotificationBaseId = 7100;

/// Ajustes del mensaje del día, mensajes guardados y programación de la
/// notificación. Todo local.
class DailyMessageModel extends ChangeNotifier {
  final DailyNotifier? notifier;

  /// Catálogo actual (lo da [HomeModel]); vacío mientras carga.
  List<Song> Function() songs;

  /// Refresco del widget de inicio; sin él solo se escriben las preferencias.
  final WidgetBridge? widgetBridge;

  /// Portadas para el widget; sin él las entradas van sin imagen.
  final WidgetCoverStore? coverStore;

  DailyMessageModel({this.notifier, List<Song> Function()? songs, this.widgetBridge, this.coverStore})
      : songs = songs ?? (() => const []);

  bool _enabled = true;
  bool _notify = true;
  int _hour = 8;
  int _minute = 0;
  final List<SavedMessage> _saved = [];
  bool _loaded = false;

  bool get enabled => _enabled;
  bool get notify => _notify;
  int get hour => _hour;
  int get minute => _minute;
  bool get isLoaded => _loaded;

  /// Guardados, el más reciente primero.
  List<SavedMessage> get saved => List.unmodifiable(_saved);

  DailyMessage messageOf(DateTime day) => messageFor(day);
  Song? songOf(DateTime day) => songFor(messageFor(day), songs(), day);

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _enabled = p.getBool(kDailyMessageEnabled) ?? true;
      _notify = p.getBool(kDailyMessageNotify) ?? true;
      _hour = (p.getInt(kDailyMessageHour) ?? 8).clamp(0, 23);
      _minute = (p.getInt(kDailyMessageMinute) ?? 0).clamp(0, 59);
      _saved.clear();
      final raw = p.getString(kSavedMessages);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final m in decoded.whereType<Map>()) {
            final s = SavedMessage.fromJson(Map<String, dynamic>.from(m));
            if (s != null) _saved.add(s);
          }
        }
      }
      _sortSaved();
    } catch (e) {
      debugPrint('DailyMessageModel: no se pudieron leer los ajustes ($e)');
    }
    _loaded = true;
    notifyListeners();
    await publishWidget();
  }

  /// Mensajes de los [kWidgetDays] días que empiezan en [now], con la canción
  /// del día si el catálogo ya cargó.
  List<WidgetDailyEntry> widgetEntries(DateTime now) {
    final catalog = songs();
    return [for (var i = 0; i < kWidgetDays; i++) _widgetEntry(DateTime(now.year, now.month, now.day + i), catalog)];
  }

  static WidgetDailyEntry _widgetEntry(DateTime day, List<Song> catalog) {
    final msg = messageFor(day);
    final song = songFor(msg, catalog, day);
    return WidgetDailyEntry(
      day: dayKey(day),
      text: msg.text,
      source: msg.source,
      songId: song?.songid == null ? null : '${song!.songid}',
      songTitle: song?.title,
      coverUrl: song?.pic,
    );
  }

  /// Deja los mensajes en preferencias para el widget y le pide refrescar.
  /// Un fallo aquí nunca afecta al mensaje del día en la app.
  Future<void> publishWidget({DateTime? now}) async {
    try {
      final p = await SharedPreferences.getInstance();
      final entries = widgetEntries(now ?? DateTime.now());
      // Solo la portada de hoy: el widget no muestra la de otros días.
      final store = coverStore;
      if (store != null && entries.isNotEmpty) {
        entries[0] = entries[0].withCover(await store.ensure(entries[0].coverUrl, 'day'));
      }
      await p.setString(kWidgetDaily, jsonEncode([for (final e in entries) e.toJson()]));
      await widgetBridge?.refresh();
    } catch (e) {
      debugPrint('widget de inicio: no se pudo publicar el mensaje ($e)');
    }
  }

  Future<void> setEnabled(bool v) async {
    _enabled = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(kDailyMessageEnabled, v);
  }

  Future<void> setNotify(bool v) async {
    _notify = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(kDailyMessageNotify, v);
    await reschedule();
  }

  Future<void> setTime(int hour, int minute) async {
    _hour = hour.clamp(0, 23);
    _minute = minute.clamp(0, 59);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt(kDailyMessageHour, _hour);
    await p.setInt(kDailyMessageMinute, _minute);
    await reschedule();
  }

  // Guardados

  bool isSaved(DailyMessage m, DateTime day) => _saved.any((s) => s.key == '${dayKey(day)}|${m.text}');

  Future<void> toggleSaved(DailyMessage m, DateTime day, {Song? song, DateTime? now}) async {
    final key = '${dayKey(day)}|${m.text}';
    final i = _saved.indexWhere((s) => s.key == key);
    if (i >= 0) {
      _saved.removeAt(i);
    } else {
      _saved.add(SavedMessage(
          text: m.text, source: m.source, day: dayKey(day), savedAt: now ?? DateTime.now(),
          songId: song?.songid == null ? null : '${song!.songid}'));
      _sortSaved();
    }
    notifyListeners();
    await _persistSaved();
  }

  Future<void> remove(SavedMessage s) async {
    _saved.removeWhere((e) => e.key == s.key);
    notifyListeners();
    await _persistSaved();
  }

  /// Deshacer: vuelve a poner un guardado quitado.
  Future<void> restore(SavedMessage s) async {
    if (_saved.any((e) => e.key == s.key)) return;
    _saved.add(s);
    _sortSaved();
    notifyListeners();
    await _persistSaved();
  }

  /// Respaldo: deja exactamente [items] como guardados.
  Future<void> replaceSaved(List<SavedMessage> items) async {
    _saved
      ..clear()
      ..addAll(items);
    _sortSaved();
    notifyListeners();
    await _persistSaved();
  }

  void _sortSaved() => _saved.sort((a, b) => b.day.compareTo(a.day) != 0 ? b.day.compareTo(a.day) : b.savedAt.compareTo(a.savedAt));

  Future<void> _persistSaved() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(kSavedMessages, jsonEncode([for (final s in _saved) s.toJson()]));
  }

  // Notificación

  void Function(DateTime day)? _openHandler;
  DateTime? _pendingOpen;

  /// Inicializa el plugin y atiende la notificación que abrió la app.
  Future<void> initNotifications() async {
    final n = notifier;
    if (n == null) return;
    try {
      await n.init(_onPayload);
      _onPayload(await n.launchPayload());
    } catch (e) {
      debugPrint('mensaje del día: notificaciones no disponibles ($e)');
    }
  }

  void _onPayload(String? payload) {
    if (payload == null || !payload.startsWith('daily:')) return;
    final day = parseDayKey(payload.substring(6));
    if (day == null) return;
    final h = _openHandler;
    if (h == null) {
      _pendingOpen = day;
    } else {
      h(day);
    }
  }

  /// La pestaña principal pone aquí cómo abrir la canción del día tocado.
  void attachOpenHandler(void Function(DateTime day) handler) {
    _openHandler = handler;
    final p = _pendingOpen;
    _pendingOpen = null;
    if (p != null) handler(p);
  }

  void detachOpenHandler() => _openHandler = null;

  /// Notificaciones de los próximos [kDailyNotificationDays] días a la hora
  /// elegida, cada una con el mensaje de su día.
  ///
  /// Decisión: el texto cambia cada día, así que no sirve una notificación
  /// repetida (`matchDateTimeComponents`). En vez de programar solo la
  /// próxima (que dejaría de llegar si la app no se abre), se deja una semana
  /// programada y se rehace al abrir la app, al cambiar la hora y al
  /// activar el aviso. Si el teléfono pasa más de una semana sin abrir la
  /// app, los avisos se detienen hasta la siguiente apertura.
  List<ScheduledDaily> plan(DateTime now) {
    final catalog = songs();
    final out = <ScheduledDaily>[];
    var first = DateTime(now.year, now.month, now.day, _hour, _minute);
    if (!first.isAfter(now)) first = DateTime(now.year, now.month, now.day + 1, _hour, _minute);
    for (var i = 0; i < kDailyNotificationDays; i++) {
      final at = DateTime(first.year, first.month, first.day + i, _hour, _minute);
      final msg = messageFor(at);
      final song = songFor(msg, catalog, at);
      final title = msg.isVerse ? 'Mensaje de hoy · ${msg.source}' : 'Mensaje de hoy';
      final listen = song == null ? 'Toca para escuchar la canción del día' : 'Toca para escuchar ${song.title ?? ''}';
      out.add(ScheduledDaily(
        id: kDailyNotificationBaseId + i,
        at: at,
        title: title,
        body: '${msg.text}\n$listen',
        payload: 'daily:${dayKey(at)}',
      ));
    }
    return out;
  }

  Iterable<int> get _ids => List.generate(kDailyNotificationDays, (i) => kDailyNotificationBaseId + i);

  Future<void> reschedule({DateTime? now}) async {
    // El widget se actualiza aunque no haya notificaciones (iOS, tests).
    await publishWidget(now: now);
    final n = notifier;
    if (n == null) return;
    try {
      await n.cancel(_ids);
      if (_notify) await n.schedule(plan(now ?? DateTime.now()));
    } catch (e) {
      debugPrint('mensaje del día: no se pudo programar ($e)');
    }
  }

  bool _scheduledWithCatalog = false;

  /// Al arrancar: reprograma una vez por sesión cuando el catálogo ya está,
  /// para que la notificación nombre la canción.
  Future<void> scheduleOnceWithCatalog() async {
    if (_scheduledWithCatalog || !_loaded || songs().isEmpty) return;
    _scheduledWithCatalog = true;
    await reschedule();
  }
}
