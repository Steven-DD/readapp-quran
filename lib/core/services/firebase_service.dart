import 'dart:async';
import 'dart:developer';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:timeago/timeago.dart' as timeago;

/// Centralized Firebase initialization and setup.
class FirebaseService {
  FirebaseService._();
  static final instance = FirebaseService._();

  bool _initialized = false;

  @pragma('vm:entry-point')
  static Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
    await Firebase.initializeApp();
    log('Handling a background message: ${message.messageId}', name: 'FirebaseService');
  }

  /// Initialize Firebase + timeago locale.
  ///
  /// FCM setup (permission dialog, topic subscription) is fire-and-forget on
  /// purpose: topic subscription performs a network request that would hang
  /// the whole startup path when the device is offline. First frame must not
  /// depend on it.
  Future<void> init() async {
    if (_initialized) return;

    try {
      await Firebase.initializeApp();

      // Setup Arabic timeago locale.
      timeago.setLocaleMessages('ar', timeago.ArMessages());
      timeago.setDefaultLocale('ar');

      _initialized = true;
      log('✅ FirebaseService initialized', name: 'FirebaseService');
    } catch (e, st) {
      log('❌ FirebaseService init error: $e',
          name: 'FirebaseService', stackTrace: st);
    }

    // Never block startup on FCM (needs network + user interaction).
    unawaited(_setupFcm());
  }

  Future<void> _setupFcm() async {
    try {
      final messaging = FirebaseMessaging.instance;

      // Local permission dialog — driven by the user, no timeout needed, but
      // never let it delay first frame (already unawaited by the caller).
      await messaging.requestPermission();

      // Network-bound: guard with a timeout so offline devices fail fast.
      try {
        await messaging
            .subscribeToTopic('all')
            .timeout(const Duration(seconds: 10));
      } catch (e) {
        log('ℹ️ FCM topic subscription skipped: $e', name: 'FirebaseService');
      }

      // Set foreground notification presentation options.
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        log('Got a message whilst in the foreground!', name: 'FirebaseService');
        if (message.notification != null) {
          log('Message also contained a notification: ${message.notification}', name: 'FirebaseService');
        }
      });
    } catch (e, st) {
      log('ℹ️ FCM setup unavailable: $e', name: 'FirebaseService', stackTrace: st);
    }
  }

  /// Gets the current FCM token for this device.
  Future<String?> getToken() async {
    try {
      return await FirebaseMessaging.instance
          .getToken()
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      return null;
    }
  }
}
