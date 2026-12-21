import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/error/error_reporter.dart';
import 'ai_queue_runner.dart';
import 'background_entry.dart';

/// Android WorkManager scheduling for the AI queue. On other platforms every
/// method is a no-op and the queue drains while the app is open.
///
/// - one-off `kagoj.ai_queue.drain`: at the next wake-up, network required,
///   replaced on every reschedule;
/// - periodic `kagoj.ai_queue.periodic` (12 h): safety net, e.g. releases
///   quota-parked jobs on the 1st if the app isn't opened.
class AiBackgroundScheduler {
  const AiBackgroundScheduler();

  static const taskName = 'ai_queue_drain';
  static const oneOffName = 'kagoj.ai_queue.drain';
  static const periodicName = 'kagoj.ai_queue.periodic';
  static const periodicEvery = Duration(hours: 12);

  bool get supported => !kIsWeb && Platform.isAndroid;

  static final _network = Constraints(networkType: NetworkType.connected);

  /// Call once at app start (UI isolate).
  Future<void> initialize() async {
    if (!supported) return;
    try {
      await Workmanager().initialize(aiQueueCallbackDispatcher);
      await Workmanager().registerPeriodicTask(
        periodicName,
        taskName,
        frequency: periodicEvery,
        constraints: _network,
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, 'AiBackgroundScheduler.initialize');
    }
  }

  /// Schedules (or cancels) the one-off drain from a drain's result.
  Future<void> scheduleAfter(DrainResult result, DateTime now) async {
    if (!supported) return;
    try {
      if (!result.hasWork) {
        await Workmanager().cancelByUniqueName(oneOffName);
        return;
      }
      final at = result.runnableNow ? now : result.nextWakeUp!;
      final delay = at.isAfter(now) ? at.difference(now) : Duration.zero;
      await Workmanager().registerOneOffTask(
        oneOffName,
        taskName,
        initialDelay: delay,
        constraints: _network,
        existingWorkPolicy: ExistingWorkPolicy.replace,
      );
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, 'AiBackgroundScheduler.schedule');
    }
  }
}
