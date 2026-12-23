import 'dart:convert';

import '../../../core/notifications/notification_gateway.dart';
import '../../../database/app_database.dart';
import '../../../database/daos/reminders_dao.dart';
import '../../../database/enums.dart';
import 'reminder_text.dart';

/// What a reminder notification carries: which reminder/paper to open, and
/// a signature of what was scheduled (time, repeat, text) so a later sync
/// can tell whether it is still current.
class ReminderPayload {
  const ReminderPayload({
    required this.reminderId,
    required this.paperId,
    required this.signature,
  });

  final String reminderId;
  final String? paperId;
  final String signature;

  String encode() =>
      jsonEncode({'r': reminderId, 'p': paperId, 's': signature});

  /// Null for anything that isn't ours / malformed.
  static ReminderPayload? decode(String? raw) {
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw);
      if (m is! Map || m['r'] is! String || m['s'] is! String) return null;
      return ReminderPayload(
        reminderId: m['r'] as String,
        paperId: m['p'] as String?,
        signature: m['s'] as String,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Result of one [ReminderScheduler.sync] (for logs and tests).
typedef ReminderSyncResult = ({int scheduled, int cancelled, int unchanged});

/// Makes the OS's pending notifications match the database: schedules what
/// is missing or changed, cancels what is stale. Idempotent and safe to call
/// often — after any reminder change, on app start/resume, on a language
/// change, and after a background AI drain.
///
/// Pure Dart over [NotificationGateway], so both isolates use it.
class ReminderScheduler {
  ReminderScheduler({
    required this.db,
    required this.gateway,
    required this.language,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final NotificationGateway gateway;
  final String Function() language;
  final DateTime Function() _clock;

  /// iOS keeps at most 64 pending local notifications; stay under it on
  /// every platform. Later ones are scheduled by later syncs.
  static const maxPending = 60;

  Future<ReminderSyncResult> sync() async {
    final now = _clock();
    final text = ReminderText(language());
    final rows = await db.remindersDao.activeWithPapers();

    final candidates = <(DateTime, ScheduledNotification)>[];
    for (final row in rows) {
      final n = build(row, now, text);
      if (n != null) candidates.add((n.at, n));
    }
    candidates.sort((a, b) => a.$1.compareTo(b.$1));
    final desired = {for (final (_, n) in candidates.take(maxPending)) n.id: n};

    final pending = {for (final p in await gateway.pending()) p.id: p};
    var cancelled = 0;
    var scheduled = 0;
    var unchanged = 0;
    for (final p in pending.values) {
      if (!desired.containsKey(p.id)) {
        await gateway.cancel(p.id);
        cancelled++;
      }
    }
    for (final n in desired.values) {
      final current = ReminderPayload.decode(pending[n.id]?.payload);
      final wanted = ReminderPayload.decode(n.payload)!;
      if (current?.signature == wanted.signature) {
        unchanged++;
        continue;
      }
      if (pending.containsKey(n.id)) await gateway.cancel(n.id);
      await gateway.schedule(n);
      scheduled++;
    }
    return (scheduled: scheduled, cancelled: cancelled, unchanged: unchanged);
  }

  /// The notification for [row], or null when nothing should be pending
  /// (a one-off whose time has passed).
  static ScheduledNotification? build(
    ReminderWithPaper row,
    DateTime now,
    ReminderText text,
  ) {
    final r = row.reminder;
    final at = nextFire(r.remindAt, r.repeat, now);
    if (at == null) return null;
    final title = text.title(r, row.paper);
    final body = text.body(r, row.paper);
    // Based on the stored time (not [at]) so a repeating reminder keeps the
    // same signature from one occurrence to the next.
    final signature = [
      r.remindAt.millisecondsSinceEpoch,
      r.repeat.name,
      text.lang,
      title,
      body,
    ].join('|');
    return ScheduledNotification(
      id: r.notificationId,
      at: at,
      title: title,
      body: body,
      payload: ReminderPayload(
        reminderId: r.id,
        paperId: r.paperId,
        signature: signature,
      ).encode(),
      repeat: switch (r.repeat) {
        ReminderRepeat.none => NotificationRepeat.none,
        ReminderRepeat.monthly => NotificationRepeat.monthly,
        ReminderRepeat.yearly => NotificationRepeat.yearly,
      },
    );
  }

  /// First notify time after [now]: [remindAt] itself, or for repeating
  /// reminders the next month/year with the same day and time. Like the OS
  /// repeat, a day that a month lacks (e.g. the 31st) skips that month.
  static DateTime? nextFire(
    DateTime remindAt,
    ReminderRepeat repeat,
    DateTime now,
  ) {
    if (remindAt.isAfter(now)) return remindAt;
    switch (repeat) {
      case ReminderRepeat.none:
        return null;
      case ReminderRepeat.monthly:
        for (var i = 0; i <= 24; i++) {
          final c = _at(remindAt, now.year, now.month + i);
          if (c != null && c.isAfter(now)) return c;
        }
        return null;
      case ReminderRepeat.yearly:
        for (var i = 0; i <= 8; i++) {
          final c = _at(remindAt, now.year + i, remindAt.month);
          if (c != null && c.isAfter(now)) return c;
        }
        return null;
    }
  }

  /// [base]'s day and time in [year]/[month], or null if that month has no
  /// such day (DateTime would roll over into the next month).
  static DateTime? _at(DateTime base, int year, int month) {
    final d = DateTime(year, month, base.day, base.hour, base.minute);
    final normalizedMonth = ((month - 1) % 12) + 1;
    return d.month == normalizedMonth ? d : null;
  }
}
