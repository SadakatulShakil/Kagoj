import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/ai/ai_client.dart';
import '../../../core/ai/worker_ai_provider.dart';
import '../../../core/error/error_reporter.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/file_storage_service.dart';
import '../../../core/services/remote_config_service.dart';
import '../../../core/services/user_pref_service.dart';
import '../../../database/app_database.dart';
import '../../../database/db_service.dart';
import 'ai_job_processor.dart';
import 'ai_queue_runner.dart';
import 'background_scheduler.dart';

/// WorkManager entry point (runs in a fresh background isolate, no GetX).
@pragma('vm:entry-point')
void aiQueueCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await runBackgroundDrain();
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, 'AI queue background drain');
    }
    // Always "success": the queue has its own backoff; a WorkManager retry
    // on top would only double the attempts.
    return true;
  });
}

/// WorkManager gives a task ~10 minutes; stop well before.
const backgroundBudget = Duration(minutes: 8);

/// Builds the runner both isolates use, from already-open dependencies.
AiQueueRunner buildAiQueueRunner({
  required AppDatabase db,
  required AiClient client,
  RemoteConfigService? config,
}) {
  final rc = config ?? RemoteConfigService();
  return AiQueueRunner(
    db: db,
    processor: AiJobProcessor(
      db: db,
      client: client,
      storage: FileStorageService(),
      locale: () => UserPrefService().appLanguage,
      tempDir: getTemporaryDirectory,
      imageLongSide: () => rc.ai.imageLongSide,
      imageTargetBytes: () => rc.ai.imageTargetKb * 1024,
    ),
  );
}

Future<void> runBackgroundDrain() async {
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('Background Firebase init failed: $e');
  }
  await ErrorReporter.install();
  await UserPrefService().init();
  await FileStorageService().init();
  await RemoteConfigService().init();

  // Never creates a key: if the Keystore can't be read right now, skip
  // this run rather than risk the user's database.
  final db = await DbService.openDatabase(allowNewKey: false);
  try {
    final rc = RemoteConfigService();
    final client = WorkerAiProvider(
      config: () => rc.ai,
      idToken: AuthService().idToken,
      // The task only runs with a network constraint; real failures still
      // map to NetworkException.
      isOffline: () => false,
    );
    final result = await buildAiQueueRunner(
      db: db,
      client: client,
      config: rc,
    ).drain(budget: backgroundBudget);
    ErrorReporter.log(
      'AI queue background: ${result.outcomes.length} job(s), '
      '${result.doneCount} done',
    );
    await const AiBackgroundScheduler().scheduleAfter(result, db.clock());
  } finally {
    await db.close();
  }
}
