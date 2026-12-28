import 'package:church_of_christ/model/daily_message_model.dart';
import 'package:church_of_christ/utils/app_features.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// [DailyNotifier] real con flutter_local_notifications. Canal propio
/// («Mensaje del día»), distinto del de reproducción de audio_service.
/// Sin alarmas exactas (`inexactAllowWhileIdle`): Android puede retrasar el
/// aviso unos minutos, pero no hace falta el permiso SCHEDULE_EXACT_ALARM.
class LocalDailyNotifier implements DailyNotifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _channelId = 'gt.com.acuedd.idcmusic.channel.daily';
  static const _icon = 'ic_stat_acaplayer';

  @override
  Future<void> init(void Function(String? payload) onTap) async {
    if (!AppFeatures.dailyNotification) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('zona horaria no disponible, se usa UTC ($e)');
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
        // El permiso de iOS no se pide aquí (la app no se prueba en iOS).
        iOS: DarwinInitializationSettings(
            requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
      onDidReceiveNotificationResponse: (r) => onTap(r.payload),
    );
    _ready = true;
  }

  @override
  Future<String?> launchPayload() async {
    if (!_ready) return null;
    final d = await _plugin.getNotificationAppLaunchDetails();
    if (d == null || !d.didNotificationLaunchApp) return null;
    return d.notificationResponse?.payload;
  }

  @override
  Future<void> schedule(List<ScheduledDaily> items) async {
    if (!_ready) return;
    for (final it in items) {
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Mensaje del día',
          channelDescription: 'Un versículo o una frase cada día, con una canción sugerida',
          icon: _icon,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          enableVibration: false,
          styleInformation: BigTextStyleInformation(it.body),
        ),
        iOS: const DarwinNotificationDetails(),
      );
      await _plugin.zonedSchedule(
        id: it.id,
        scheduledDate: tz.TZDateTime.from(it.at, tz.local),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: it.title,
        body: it.body,
        payload: it.payload,
      );
    }
  }

  /// Solo cancela por id: `cancelAll` también quitaría la notificación de
  /// reproducción.
  @override
  Future<void> cancel(Iterable<int> ids) async {
    if (!_ready) return;
    for (final id in ids) {
      await _plugin.cancel(id: id);
    }
  }
}
