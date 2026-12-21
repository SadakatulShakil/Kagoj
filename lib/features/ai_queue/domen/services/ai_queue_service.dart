import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../../core/error/error_reporter.dart';
import '../../../../core/network/network_controller.dart';
import '../../../../database/app_database.dart';
import '../../../../database/enums.dart';
import '../../data/ai_queue_runner.dart';
import '../../data/background_scheduler.dart';

/// Drives the AI queue while the app is open (UI isolate).
///
/// Drains when: a new job is queued, the device comes back online, the app
/// resumes, or the earliest backoff / quota release time arrives. After
/// every drain the WorkManager task is rescheduled so work continues when
/// the app is closed.
class AiQueueService extends GetxService with WidgetsBindingObserver {
  AiQueueService({
    required this.db,
    required this.runner,
    required this.network,
    this.scheduler = const AiBackgroundScheduler(),
    this.foregroundBudget = const Duration(minutes: 5),
  });

  final AppDatabase db;
  final AiQueueRunner runner;
  final NetworkController network;
  final AiBackgroundScheduler scheduler;
  final Duration foregroundBudget;

  final _subs = <StreamSubscription<Object?>>[];
  Timer? _wakeTimer;
  bool _again = false;
  int _lastPending = 0;

  /// Last drain result (debug / tests).
  DrainResult? lastResult;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _subs
      ..add(
        db.aiJobsDao.watchCount(AiStatus.pending).listen((count) {
          // Capture added a job (or a retry/release made one runnable).
          if (count > _lastPending) unawaited(kick());
          _lastPending = count;
        }),
      )
      ..add(network.onReconnect.listen((_) => unawaited(kick())));
    unawaited(kick());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // The WorkManager isolate writes through its own connection; drift
    // streams here don't see that, so tell them to re-query.
    db.markTablesUpdated([
      db.papers,
      db.paperFields,
      db.reminders,
      db.aiJobs,
      db.quotaLedger,
    ]);
    unawaited(kick());
  }

  /// Starts a drain (or queues one more if a drain is running).
  Future<void> kick() async {
    if (runner.isRunning) {
      _again = true;
      return;
    }
    try {
      do {
        _again = false;
        if (network.isOffline) {
          // Let WorkManager pick it up as soon as there is a network.
          await scheduler.scheduleAfter(
            DrainResult(
              outcomes: const [],
              runnableNow: await db.aiJobsDao.nextRunnable() != null,
              nextWakeUp: await db.aiJobsDao.nextWakeUp(),
            ),
            db.clock(),
          );
          return;
        }
        final result = await runner.drain(budget: foregroundBudget);
        lastResult = result;
        _armTimer(result);
        await scheduler.scheduleAfter(result, db.clock());
        // Budget ran out with work left and nothing said stop: go on.
        final stopped = result.lastOutcome?.stopsDrain ?? false;
        if (result.runnableNow && !stopped) _again = true;
      } while (_again);
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, 'AiQueueService.kick');
    }
  }

  /// "Try again" on a failed paper.
  Future<void> retry(String paperId) async {
    await db.aiJobsDao.retryFailed(paperId);
    await kick();
  }

  void _armTimer(DrainResult result) {
    _wakeTimer?.cancel();
    final at = result.nextWakeUp;
    if (at == null) return;
    final delay = at.difference(db.clock());
    // Timers only matter while the app is open; WorkManager covers longer.
    if (delay > const Duration(hours: 6)) return;
    _wakeTimer = Timer(
      delay.isNegative ? Duration.zero : delay,
      () => unawaited(kick()),
    );
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _wakeTimer?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    super.onClose();
  }
}
