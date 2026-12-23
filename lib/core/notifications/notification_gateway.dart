import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// How a scheduled notification repeats (OS-side, so it keeps firing even
/// if the app is never opened).
enum NotificationRepeat { none, monthly, yearly }

/// One notification the OS currently has pending.
class PendingNotification {
  const PendingNotification({required this.id, this.payload});
  final int id;
  final String? payload;
}

/// One notification to schedule.
class ScheduledNotification {
  const ScheduledNotification({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.payload,
    this.repeat = NotificationRepeat.none,
  });

  final int id;

  /// Local wall-clock time of the (first) notification.
  final DateTime at;
  final String title;
  final String body;
  final String payload;
  final NotificationRepeat repeat;
}

/// The OS notification API the app needs — local reminders only (no FCM).
/// Faked in tests; [LocalNotificationGateway] in the app and the
/// WorkManager isolate.
abstract interface class NotificationGateway {
  /// Plugin + timezone + channel. Idempotent. Never asks for permission
  /// (onboarding / the "turn on" banner do, after a rationale).
  Future<void> init({required String channelName, String? channelDescription});

  Future<List<PendingNotification>> pending();
  Future<void> schedule(ScheduledNotification n);
  Future<void> cancel(int id);

  /// Payload of the notification that launched the app, if any.
  Future<String?> launchPayload();

  /// Payloads of notifications tapped while the app is running.
  Stream<String> get taps;
}

/// [NotificationGateway] on flutter_local_notifications.
class LocalNotificationGateway implements NotificationGateway {
  LocalNotificationGateway._();
  static final LocalNotificationGateway _instance =
      LocalNotificationGateway._();
  factory LocalNotificationGateway() => _instance;

  /// Importance is fixed when a channel is first created: change the id
  /// (`_v2`) if it ever has to change.
  static const channelId = 'kagoj_reminders_v1';
  static const smallIcon = 'ic_stat_kagoj';

  /// Bangladesh has no DST; used when the device zone can't be read.
  static const fallbackZone = 'Asia/Dhaka';

  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<String>.broadcast();
  Future<void>? _init;
  String _channelName = 'Reminders';
  String? _channelDescription;

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<void> init({
    required String channelName,
    String? channelDescription,
  }) async {
    _channelName = channelName;
    _channelDescription = channelDescription;
    await (_init ??= _doInit());
    // Re-creating with the same id updates the name (e.g. language change).
    await _createChannel();
  }

  Future<void> _doInit() async {
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation(fallbackZone));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(smallIcon),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        final p = r.payload;
        if (p != null) _taps.add(p);
      },
    );
  }

  Future<void> _createChannel() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      AndroidNotificationChannel(
        channelId,
        _channelName,
        description: _channelDescription,
        importance: Importance.high,
      ),
    );
  }

  @override
  Future<List<PendingNotification>> pending() async => [
    for (final r in await _plugin.pendingNotificationRequests())
      PendingNotification(id: r.id, payload: r.payload),
  ];

  @override
  Future<void> schedule(ScheduledNotification n) => _plugin.zonedSchedule(
    id: n.id,
    title: n.title,
    body: n.body,
    payload: n.payload,
    scheduledDate: tz.TZDateTime.from(n.at, tz.local),
    // Inexact on purpose: a bill reminder may be a few minutes late in
    // Doze; exact alarms need a restricted permission on Android 14+.
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    matchDateTimeComponents: switch (n.repeat) {
      NotificationRepeat.none => null,
      NotificationRepeat.monthly => DateTimeComponents.dayOfMonthAndTime,
      NotificationRepeat.yearly => DateTimeComponents.dateAndTime,
    },
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        _channelName,
        channelDescription: _channelDescription,
        icon: smallIcon,
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        styleInformation: BigTextStyleInformation(n.body),
        autoCancel: true,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentSound: true,
      ),
    ),
  );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<String?> launchPayload() async {
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp ?? false) {
        return details!.notificationResponse?.payload;
      }
    } catch (e) {
      debugPrint('Notification launch details failed: $e');
    }
    return null;
  }
}
