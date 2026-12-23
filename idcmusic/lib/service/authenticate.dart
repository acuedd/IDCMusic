import 'dart:io';

import 'package:church_of_christ/service/base_repository.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Status { uninitialized, authenticated, authenticating, unauthenticated }

/// Inicio de sesión con Google a través de Firebase Auth, y registro del
/// usuario en el backend (`registerUser` + `login`).
///
/// Si Firebase no está configurado en esta build (falta
/// `google-services.json`), [available] es falso y los métodos no hacen nada.
class Authentication with ChangeNotifier {
  FirebaseAuth? _auth;
  User? _user;
  Status _status = Status.uninitialized;
  bool _logged = false;
  bool _googleReady = false;

  Authentication.instance() {
    try {
      _auth = FirebaseAuth.instance;
      _auth!.authStateChanges().listen(_onAuthStateChanged);
    } catch (e) {
      debugPrint('Authentication: Firebase no disponible ($e)');
      _auth = null;
    }
  }

  bool get available => _auth != null;
  Status get status => _status;
  User? get user => _user;
  bool get logged => _logged;

  Future<bool> signIn(String email, String password) async {
    final auth = _auth;
    if (auth == null) return false;
    try {
      _status = Status.authenticating;
      notifyListeners();
      await auth.signInWithEmailAndPassword(email: email, password: password);
      return true;
    } catch (e) {
      _status = Status.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  Future<void> _ensureGoogle() async {
    if (_googleReady) return;
    await GoogleSignIn.instance.initialize();
    _googleReady = true;
  }

  Future<bool> signInWithGoogle() async {
    final auth = _auth;
    if (auth == null) return false;
    try {
      _status = Status.authenticating;
      notifyListeners();
      await _ensureGoogle();
      final GoogleSignInAccount googleUser = await GoogleSignIn.instance.authenticate();
      final idToken = googleUser.authentication.idToken;
      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final value = await auth.signInWithCredential(credential);
      final myUser = value.user;
      if (myUser == null) throw StateError('Firebase no devolvió usuario');

      final email = myUser.email ?? googleUser.email;
      final username = email.split("@").first;

      final response = await BaseRepository.registerUser(
        username: username,
        email: email,
        firstname: myUser.displayName,
        lastname: myUser.displayName,
        phone: myUser.phoneNumber,
        token: myUser.uid,
      );

      if (response["valido"] == 1) {
        final sharedPreferences = await SharedPreferences.getInstance();
        await sharedPreferences.setString("userloged", '${response["userid"]}');
        await sharedPreferences.setString("googleUID", myUser.uid);

        final packageInfo = await PackageInfo.fromPlatform();
        final responseLogin = await BaseRepository.login(
          username: username,
          password: myUser.uid,
          appversion: packageInfo.version,
          appname: packageInfo.packageName,
          os: Platform.operatingSystem,
          deviceId: await _getId(),
        );
        if (responseLogin["valido"] == 1) {
          await sharedPreferences.setString("tokenGenius", '${responseLogin["udid"]}');
        }
      }
      return true;
    } catch (e) {
      final sharedPreferences = await SharedPreferences.getInstance();
      await sharedPreferences.remove("userloged");
      debugPrint("Authentication: error en Google Sign-In: $e");
      _status = Status.unauthenticated;
      notifyListeners();
      return false;
    }
  }

  /// Identificador del dispositivo para el backend. `androidId` ya no está
  /// disponible en device_info_plus; se usa el id de build como aproximación.
  static Future<String> _getId() async {
    final deviceInfo = DeviceInfoPlugin();
    if (Platform.isIOS) {
      final ios = await deviceInfo.iosInfo;
      return ios.identifierForVendor ?? 'ios-unknown';
    }
    final android = await deviceInfo.androidInfo;
    return android.id;
  }

  Future<void> signOut() async {
    final sharedPreferences = await SharedPreferences.getInstance();
    await sharedPreferences.remove("userloged");
    await sharedPreferences.remove("googleUID");
    await sharedPreferences.remove("tokenGenius");
    await _auth?.signOut();
    if (_googleReady) await GoogleSignIn.instance.signOut();
    _status = Status.unauthenticated;
    _logged = false;
    notifyListeners();
  }

  void _onAuthStateChanged(User? firebaseUser) {
    if (firebaseUser == null) {
      _status = Status.unauthenticated;
      _logged = false;
    } else {
      _user = firebaseUser;
      _status = Status.authenticated;
      _logged = true;
    }
    notifyListeners();
  }
}
