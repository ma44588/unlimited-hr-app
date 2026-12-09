import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';

/// Real push (Firebase Cloud Messaging → APNs on iPhone). Works only after the project has been
/// connected to Firebase (GoogleService-Info.plist / google-services.json); until then every call
/// is a silent no-op and the app falls back to checking the server while it is open.
class Push {
  static bool _firebase = false;
  static bool active = false; // a token reached the server: the phone shows notifications itself
  static StreamSubscription<String>? _refresh;

  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      await Firebase.initializeApp();
      _firebase = true;
      // In the foreground the app shows its own banner (from the inbox), so iOS must not add a second one.
      await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(alert: false, badge: true, sound: false);
    } catch (e) {
      debugPrint('Push disabled: $e');
    }
  }

  /// Fired when a push arrives while the app is open.
  static Stream<RemoteMessage> get onForeground => _firebase ? FirebaseMessaging.onMessage : const Stream.empty();

  /// Asks permission, gets the device token and sends it to the server. Safe to call on every start.
  static Future<void> register(ApiClient api) async {
    if (!_firebase || api.session.isDemo) return;
    try {
      final fm = FirebaseMessaging.instance;
      final perm = await fm.requestPermission(alert: true, badge: true, sound: true);
      if (perm.authorizationStatus == AuthorizationStatus.denied) return;
      if (!kIsWeb && Platform.isIOS) {
        // The FCM token needs the APNs token first; it can take a moment after permission.
        for (var i = 0; i < 10 && await fm.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
      final token = await fm.getToken();
      if (token == null) return;
      await _send(api, token);
      _refresh ??= fm.onTokenRefresh.listen((t) => _send(api, t));
    } catch (e) {
      debugPrint('Push register failed: $e');
    }
  }

  static Future<void> _send(ApiClient api, String token) async {
    try {
      await api.post('/device/push-token', {'token': token, 'platform': Platform.isIOS ? 'ios' : 'android'});
      active = true;
    } on ApiException catch (e) {
      if (e.code != 'not_found') debugPrint('push-token: ${e.code}');
    } catch (_) {}
  }
}
