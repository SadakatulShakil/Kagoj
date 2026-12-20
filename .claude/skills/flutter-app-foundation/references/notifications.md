# notifications.md — channels, FCM, heads-up fix, token sync

Three pieces: `NotificationService` (local notifications + channels),
`FirebaseService` (FCM lifecycle), `FcmSyncService` (push token to backend).
Replace `your_app` / `bd.gov.x.app`.

## THE heads-up / "Miscellaneous" fix (read first)
Symptom: notification only shows as a status-bar icon (vibrate/sound) with no
pop-up banner, under a "Miscellaneous" channel.
Cause: for **background/terminated** FCM *notification* messages, the Android
**system** posts the notification (your Dart doesn't run) and needs a manifest
default channel. If missing (or the payload names a non-existent channel), FCM uses
its `fcm_fallback_notification_channel` ("Miscellaneous", IMPORTANCE_DEFAULT = no
heads-up).
Fixes (all three):
1. Create high-importance channels at startup (below).
2. AndroidManifest `<application>` meta-data:
   `com.google.firebase.messaging.default_notification_channel_id` = your general
   channel id (e.g. `your_app_general_channel`). (+ a monochrome
   `default_notification_icon`, NOT the full-color launcher icon.)
3. Backend payload must set `android.notification.channel_id` to an existing high
   channel, or omit it (then the manifest default is used).
Also: channel importance is **locked at first creation** — if you change
importance later, change the channel **id** (`_v2`) too.

## `core/services/notification_service.dart` (essentials)
```dart
class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final _plugin = FlutterLocalNotificationsPlugin();
  String? _pendingPayload;
  Future<void>? _initFuture;

  Future<void> init() => _initFuture ??= _doInit();

  Future<void> _doInit() async {
    const androidInit = AndroidInitializationSettings('ic_launcher'); // TODO monochrome ic_stat_notify
    const iOSInit = DarwinInitializationSettings(
      requestAlertPermission: true, requestBadgePermission: true,
      requestSoundPermission: true, requestCriticalPermission: true,
    );
    await _plugin.initialize(
      const InitializationSettings(android: androidInit, iOS: iOSInit),
      onDidReceiveNotificationResponse: (r) { _pendingPayload = r.payload; _tryNavigateNow(); },
      onDidReceiveBackgroundNotificationResponse: _staticBgTapHandler,
    );
    await _createChannels();
    await _checkTerminatedTap();
  }

  @pragma('vm:entry-point')
  static void _staticBgTapHandler(NotificationResponse r) =>
      NotificationService()._pendingPayload = r.payload;

  Future<void> _createChannels() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;
    const alert = AndroidNotificationChannel(
      'your_app_alert_channel', 'Alerts',
      description: 'Severe alerts — always audible',
      importance: Importance.max, playSound: true, enableVibration: true, showBadge: true,
    );
    const general = AndroidNotificationChannel(
      'your_app_general_channel', 'General Notifications',
      description: 'General updates',
      importance: Importance.high, playSound: true, showBadge: true,
    );
    await android.createNotificationChannel(alert);
    await android.createNotificationChannel(general);
    // Do NOT request permission here — channel creation doesn't need it, and
    // this runs in _deferredInit (before onboarding). Permission is requested in
    // FirebaseService.init() AFTER the onboarding rationale slide.
  }

  Future<void> showNotification({required int id, String? title, String? body, String? payload}) async {
    final isAlert = payload == 'alert';
    final details = Platform.isAndroid
        ? NotificationDetails(android: AndroidNotificationDetails(
            isAlert ? 'your_app_alert_channel' : 'your_app_general_channel',
            isAlert ? 'Alerts' : 'General Notifications',
            icon: 'ic_launcher',
            importance: Importance.max, priority: Priority.max, playSound: true,
            styleInformation: const BigTextStyleInformation(''), autoCancel: true,
          ))
        : const NotificationDetails(iOS: DarwinNotificationDetails(
            presentAlert: true, presentBadge: true, presentSound: true));
    await _plugin.show(id, title, body, details, payload: payload);
  }

  // _checkTerminatedTap(): getNotificationAppLaunchDetails() → store payload for HomeController.onReady.
  // handlePendingNavigation(): consume _pendingPayload and navigate (called from HomeController.onReady).
}
```

## `core/services/firebase_service.dart` (FCM lifecycle)
```dart
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage m) async {
  // notification messages are shown by the system; only showNotification here for DATA-only.
}

class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();
  final _fcm = FirebaseMessaging.instance;
  final _notif = NotificationService();
  String? _pendingFcmPayload;
  Future<void>? _initFuture;

  Future<void> init() => _initFuture ??= _doInit();

  Future<void> _doInit() async {
    await _notif.init();                      // channels must exist before any push
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    final settings = await _fcm.requestPermission(alert: true, badge: true, sound: true);
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;

    await _fcm.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true); // iOS
    await _refreshToken();

    _fcm.onTokenRefresh.listen((t) async {
      await UserPrefService().saveFireBaseData(t);
      unawaited(FcmSyncService().syncFcmToken(token: t));   // rotation → push to backend
    });

    // Foreground: FCM is silent on Android → show locally on the high channel.
    FirebaseMessaging.onMessage.listen((m) async {
      await _notif.showNotification(
        id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title: m.notification?.title ?? '', body: m.notification?.body ?? '',
        payload: m.data['type'] ?? 'general',
      );
    });

    // Background tap: navigator is ready → navigate directly.
    FirebaseMessaging.onMessageOpenedApp.listen((m) =>
        Get.to(() => const NotificationPage(), arguments: {'type': m.data['type'] ?? 'general'}));

    // Terminated tap: store, let HomeController.onReady consume.
    final initial = await _fcm.getInitialMessage();
    if (initial != null) _pendingFcmPayload = initial.data['type'] ?? 'general';
  }

  void handlePendingFcmNavigation() { /* consume _pendingFcmPayload in HomeController.onReady */ }

  Future<void> _refreshToken() async {
    if (Platform.isIOS) { if (await _fcm.getAPNSToken() == null) { await Future.delayed(const Duration(seconds: 2)); } }
    final token = await _fcm.getToken().timeout(const Duration(seconds: 6), onTimeout: () => null);
    if (token != null) await UserPrefService().saveFireBaseData(token);
  }
}
```
Call `FirebaseService().init()` on the **splash AFTER onboarding** (so the OS prompt
follows the rationale slide), not in `main`.

## `core/services/fcm_sync_service.dart` (push token to backend)
```dart
class FcmSyncService {
  FcmSyncService._internal();
  static final FcmSyncService _instance = FcmSyncService._internal();
  factory FcmSyncService() => _instance;

  Future<void> syncFcmToken({String? token}) async {
    if (!UserPrefService().isLoggedIn) return;
    final t = token ?? UserPrefService().fcmToken ?? await FirebaseMessaging.instance.getToken();
    if (t == null || t.isEmpty) return;
    if (t == UserPrefService().lastSyncedFcmToken) return;   // guard: no-op if unchanged
    try { await UserPrefService().updateProfile(fcmToken: t); } catch (_) { /* retry next trigger */ }
  }
  Future<void> deleteToken() => FirebaseMessaging.instance.deleteToken(); // user logout only
}
```
**Three sync triggers:** after login/OTP success, on app start while authed
(HomeController.onInit), and `onTokenRefresh` (above).

## Permission timing summary
`NotificationService.init()` (channels, no permission) → `_deferredInit` in main.
`FirebaseService.init()` (permission + listeners) → splash, after onboarding.
