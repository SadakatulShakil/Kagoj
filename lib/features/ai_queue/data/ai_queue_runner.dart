import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../database/app_database.dart';
import 'ai_job_processor.dart';

@immutable
class DrainResult {
  const DrainResult({
    required this.outcomes,
    required this.runnableNow,
    required this.nextWakeUp,
  });

  final List<AiJobOutcome> outcomes;

  /// Jobs are runnable right now but the drain stopped early (budget, or
  /// offline / AI off — the caller decides from [lastOutcome]).
  final bool runnableNow;

  /// Earliest future time a pending or quota-parked job becomes runnable.
  final DateTime? nextWakeUp;

  AiJobOutcome? get lastOutcome => outcomes.isEmpty ? null : outcomes.last;
  int get doneCount => outcomes.where((o) => o == AiJobOutcome.done).length;

  /// Whether a scheduler should come back later at all.
  bool get hasWork => runnableNow || nextWakeUp != null;
}

/// Runs jobs until the queue is empty, a job says stop (offline, AI off,
/// quota) or the time [budget] is spent. One drain at a time per isolate;
/// across isolates the DAO's atomic claim prevents double work.
class AiQueueRunner {
  AiQueueRunner({required this.db, required this.processor});

  final AppDatabase db;
  final AiJobProcessor processor;

  Future<DrainResult>? _running;

  bool get isRunning => _running != null;

  /// Joins a drain already in progress instead of starting a second one.
  Future<DrainResult> drain({
    int maxJobs = 50,
    Duration budget = const Duration(minutes: 8),
  }) {
    return _running ??= _drain(maxJobs, budget).whenComplete(() {
      _running = null;
    });
  }

  Future<DrainResult> _drain(int maxJobs, Duration budget) async {
    final dao = db.aiJobsDao;
    await dao.resetStaleProcessing();
    await dao.releaseDueWaitingQuota();

    final watch = Stopwatch()..start();
    final outcomes = <AiJobOutcome>[];
    while (outcomes.length < maxJobs && watch.elapsed < budget) {
      final outcome = await processor.processNext();
      if (outcome == AiJobOutcome.empty) break;
      outcomes.add(outcome);
      if (outcome.stopsDrain) break;
    }

    final now = db.clock();
    final next = await dao.nextWakeUp();
    return DrainResult(
      outcomes: List.unmodifiable(outcomes),
      runnableNow: await dao.nextRunnable() != null,
      nextWakeUp: next != null && next.isAfter(now) ? next : null,
    );
  }
}
