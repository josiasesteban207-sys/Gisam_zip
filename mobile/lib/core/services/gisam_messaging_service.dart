import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Handles Firebase Cloud Messaging lifecycle and message delivery.
///
/// Foreground presentation is intentionally left to the dedicated local
/// notifications integration (section 5.25).
@pragma('vm:entry-point')
Future<void> gisamFirebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Firebase is initialized in the main isolate. The background isolate
  // needs its own Firebase initialization before using Firebase services.
  await Firebase.initializeApp();
}

class GisamMessagingService {
  GisamMessagingService._();

  static final GisamMessagingService instance = GisamMessagingService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final StreamController<RemoteMessage> _foregroundMessages =
      StreamController<RemoteMessage>.broadcast();
  final StreamController<RemoteMessage> _openedMessages =
      StreamController<RemoteMessage>.broadcast();

  String? _fcmToken;
  bool _initialized = false;

  String? get token => _fcmToken;
  Stream<RemoteMessage> get foregroundMessages => _foregroundMessages.stream;
  Stream<RemoteMessage> get openedMessages => _openedMessages.stream;

  Future<void> initialize() async {
    if (_initialized) return;

    FirebaseMessaging.onBackgroundMessage(
      gisamFirebaseMessagingBackgroundHandler,
    );

    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      final allowed = settings.authorizationStatus ==
              AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;

      if (allowed) {
        _fcmToken = await _messaging.getToken();
      }

      _messaging.onTokenRefresh.listen((token) {
        _fcmToken = token;
      });

      FirebaseMessaging.onMessage.listen(_foregroundMessages.add);
      FirebaseMessaging.onMessageOpenedApp.listen(_openedMessages.add);

      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _openedMessages.add(initialMessage);
      }

      _initialized = true;
    } catch (error, stackTrace) {
      // FCM must not prevent GISAM from opening when push configuration or
      // notification permissions are unavailable on a device.
      debugPrint('GISAM FCM initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }
}
