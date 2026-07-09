import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'local_cache.dart';
import 'ua_disguise.dart';

// ============================================================
// PUSH PIPELINE — Firebase Messaging + local display
// ============================================================
// Cold taps (app was killed when the push arrived) save the payload
// URL in secure storage so the next boot opens it in the WebView.
// Warm taps (app in background / foreground) deliver the URL live
// via [onOpenDestination] and are NEVER persisted — per the TZ,
// warm-tap URLs are one-shot.
//
// The Android notification channel id below must match the value
// declared in the manifest under
// `com.google.firebase.messaging.default_notification_channel_id`.
// The small icon is a dedicated flame drawable (never the launcher
// icon miniature).
// ============================================================

// Per-project unique channel identifiers. If you fork this project,
// rename BOTH strings and update AndroidManifest.xml in tandem —
// they appear as literals in the compiled artefact.
const String pushChannelId = 'drift_alerts';
const String pushChannelLabel = 'Drift Chase Updates';
const String _smallIconRef = '@drawable/ic_alert';

@pragma('vm:entry-point')
Future<void> _backgroundIsolate(RemoteMessage _) async {
  // OS renders the notification directly; nothing to do here.
}

class PushPipeline {
  PushPipeline(this._cache);

  final LocalCache _cache;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _fm;
  String? _token;
  bool _wired = false;

  /// Warm push delivery — loaded straight into the visible WebView.
  void Function(String url)? onOpenDestination;

  /// Fires when FCM rotates the token → re-POST the remote body so
  /// backend targeting stays fresh.
  void Function(String token)? onTokenRotated;

  String? get token => _token;

  Future<void> spinUp() async {
    if (_wired) return;
    try {
      // `main()` calls `Firebase.initializeApp()` first, but if that
      // failed (missing google-services.json), guard here so we don't
      // throw a duplicate-app error later.
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _fm = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(_backgroundIsolate);

      await _bootstrapLocal();

      _token = await _fm!.getToken();
      _fm!.onTokenRefresh.listen((String t) {
        _token = t;
        onTokenRotated?.call(t);
      });

      FirebaseMessaging.onMessage.listen(_handleForeground);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleWarmTap);

      final RemoteMessage? initial = await _fm!.getInitialMessage();
      if (initial != null) _handleColdTap(initial);

      _wired = true;
    } catch (_) {
      // Firebase not yet configured — the app carries on with the
      // shell in "no-push" mode.
    }
  }

  Future<void> _bootstrapLocal() async {
    const AndroidInitializationSettings android =
        AndroidInitializationSettings(_smallIconRef);
    const DarwinInitializationSettings darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      settings: const InitializationSettings(android: android, iOS: darwin),
      onDidReceiveNotificationResponse: (NotificationResponse r) {
        final String? raw = r.payload;
        if (raw == null || raw.isEmpty) return;
        try {
          final Map<String, dynamic> data =
              jsonDecode(raw) as Map<String, dynamic>;
          final String? url = data['url'] as String?;
          if (url != null && url.isNotEmpty) {
            onOpenDestination?.call(url);
          }
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? androidImpl =
          _local.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          pushChannelId,
          pushChannelLabel,
          description: 'Live drops, tournaments and drift events.',
          importance: Importance.high,
        ),
      );
    }
  }

  /// Requests the Android 13+ system dialog. Also records the
  /// os-denied flag so the invite screen does not loop.
  Future<bool> requestPermission() async {
    final FirebaseMessaging? fm = _fm;
    if (fm == null) return false;
    final NotificationSettings settings = await fm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final AuthorizationStatus status = settings.authorizationStatus;
    final bool ok = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;

    await _cache.setPushGranted(ok);
    if (status == AuthorizationStatus.denied) {
      await _cache.markPushDeniedByOs();
    }
    return ok;
  }

  void _handleForeground(RemoteMessage message) async {
    final RemoteNotification? n = message.notification;
    if (n == null || !Platform.isAndroid) return;

    AndroidNotificationDetails? details;
    final String? imageUrl = n.android?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final Uint8List? bytes = await _downloadImage(imageUrl);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          pushChannelId,
          pushChannelLabel,
          importance: Importance.high,
          priority: Priority.high,
          icon: _smallIconRef,
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon:
                const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
          ),
        );
      }
    }

    details ??= const AndroidNotificationDetails(
      pushChannelId,
      pushChannelLabel,
      importance: Importance.high,
      priority: Priority.high,
      icon: _smallIconRef,
    );

    await _local.show(
      id: n.hashCode,
      title: n.title,
      body: n.body,
      notificationDetails: NotificationDetails(android: details),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  void _handleColdTap(RemoteMessage message) {
    final String? url = message.data['url'] as String?;
    if (url != null && url.isNotEmpty) {
      _cache.stashPending(url);
    }
  }

  void _handleWarmTap(RemoteMessage message) {
    final String? url = message.data['url'] as String?;
    if (url != null && url.isNotEmpty) {
      onOpenDestination?.call(url);
    }
  }

  Future<Uint8List?> _downloadImage(String url) async {
    try {
      final dynamic res = await driftHttp
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return res.bodyBytes as Uint8List;
    } catch (_) {}
    return null;
  }
}
