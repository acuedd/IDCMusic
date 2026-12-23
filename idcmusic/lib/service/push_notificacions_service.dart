import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// El manejador en segundo plano debe ser una función de nivel superior.
@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  debugPrint("-----onBackground----");
  PushNotificationProvider.emit(message);
}

/// Notificaciones push (Firebase Messaging). Si Firebase no está configurado
/// en esta build, [initialize] lo registra y no hace nada más.
class PushNotificationProvider {
  static String? token;
  static bool available = false;
  static final StreamController<String> _mensajesStreamController =
      StreamController.broadcast();
  static Stream<String> get mensajes => _mensajesStreamController.stream;

  static void emit(RemoteMessage message) {
    final argumento = message.data['objeto']?.toString() ?? 'no-data';
    final cuerpo = message.data['cuerpo']?.toString() ?? 'no-data';
    final modulo = message.data['modulo']?.toString() ?? 'no-data';
    _mensajesStreamController.sink.add("$argumento&nbsp$cuerpo&nbsp$modulo");
  }

  static Future<void> initialize() async {
    try {
      await Firebase.initializeApp();
      available = true;
    } catch (e) {
      debugPrint('PushNotificationProvider: Firebase no disponible, sin push ($e)');
      return;
    }
    try {
      await requestPermission();
      final messaging = FirebaseMessaging.instance;
      token = await messaging.getToken();
      await messaging.subscribeToTopic("new_releases");
      await messaging.subscribeToTopic(Platform.isIOS ? "new_releases_ios" : "new_releases_android");
      debugPrint('FCM token: $token');

      FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);
      FirebaseMessaging.onMessage.listen(emit);
      FirebaseMessaging.onMessageOpenedApp.listen(emit);
    } catch (e) {
      debugPrint('PushNotificationProvider: error al configurar push ($e)');
    }
  }

  static Future<void> requestPermission() async {
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );
    debugPrint('User push notification status ${settings.authorizationStatus}');
  }

  static void closeStreams() {
    _mensajesStreamController.close();
  }
}
