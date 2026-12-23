import 'dart:async';

import 'package:kagoj/core/notifications/notification_gateway.dart';

/// In-memory OS notification list.
class FakeGateway implements NotificationGateway {
  final scheduled = <int, ScheduledNotification>{};
  final cancelledIds = <int>[];
  int scheduleCalls = 0;
  String? channelName;
  String? launch;
  final _taps = StreamController<String>.broadcast();

  void tap(String payload) => _taps.add(payload);

  @override
  Stream<String> get taps => _taps.stream;

  @override
  Future<void> init({
    required String channelName,
    String? channelDescription,
  }) async => this.channelName = channelName;

  @override
  Future<List<PendingNotification>> pending() async => [
    for (final n in scheduled.values)
      PendingNotification(id: n.id, payload: n.payload),
  ];

  @override
  Future<void> schedule(ScheduledNotification n) async {
    scheduleCalls++;
    scheduled[n.id] = n;
  }

  @override
  Future<void> cancel(int id) async {
    cancelledIds.add(id);
    scheduled.remove(id);
  }

  @override
  Future<String?> launchPayload() async => launch;
}
