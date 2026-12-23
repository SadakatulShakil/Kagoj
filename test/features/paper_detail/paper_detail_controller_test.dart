import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:kagoj/core/services/file_storage_service.dart';
import 'package:kagoj/core/widgets/view_state.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/paper_detail/domen/controllers/paper_detail_controller.dart';
import 'package:kagoj/features/paper_detail/models/reminder_draft.dart';

import '../../database/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestClock clock;
  late AppDatabase db;
  late Directory tmp;

  setUp(() async {
    clock = TestClock(DateTime(2026, 12, 20, 10));
    db = openTestDb(clock);
    tmp = await Directory.systemTemp.createTemp('kagoj_detail_');
    FileStorageService().initForTest(tmp.path);
  });

  tearDown(() async {
    Get.reset();
    await db.close();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 30));

  Future<PaperDetailController> make(String id) async {
    final c = Get.put(
      PaperDetailController(
        paperId: id,
        database: () async => db,
        clock: () => clock.now,
      ),
      tag: id,
    );
    await settle();
    return c;
  }

  test('saving a failed paper cancels its AI job (status none)', () async {
    final id = await db.papersDao.createPaper(samplePaper(title: ''));
    await db.aiJobsDao.enqueue(id);
    final job = (await db.aiJobsDao.claimNext())!;
    await db.aiJobsDao.markFailed(job.id, code: 'safety', retryable: false);

    final c = await make(id);
    c.startEdit();
    c.editor.value!.title.text = 'Typed by hand';
    expect(await c.saveEdit(), isTrue);
    expect(c.isEditing, isFalse);

    final paper = (await db.papersDao.getPaper(id))!;
    expect(paper.title, 'Typed by hand');
    expect(paper.aiStatus, AiStatus.none);
    expect(await db.aiJobsDao.getForPaper(id), isNull);
  });

  test('saving while AI is pending keeps the job', () async {
    final id = await db.papersDao.createPaper(samplePaper(title: ''));
    await db.aiJobsDao.enqueue(id);
    final c = await make(id);
    c.startEdit();
    c.editor.value!.title.text = 'Mine';
    expect(await c.saveEdit(), isTrue);
    expect((await db.papersDao.getPaper(id))!.aiStatus, AiStatus.pending);
    expect(await db.aiJobsDao.getForPaper(id), isNotNull);
  });

  test('invalid form: not saved, editor stays open with the error', () async {
    final id = await db.papersDao.createPaper(samplePaper());
    final c = await make(id);
    c.startEdit();
    c.editor.value!.amount.text = 'x';
    expect(await c.saveEdit(), isFalse);
    expect(c.editor.value!.errorKey.value, 'paper.edit.err_amount');
  });

  test(
    'saveReminder validates with the injected clock, then upserts',
    () async {
      final id = await db.papersDao.createPaper(samplePaper());
      final c = await make(id);

      final past = ReminderDraft(title: 'x', dueDate: DateTime(2026, 12, 21));
      expect(await c.saveReminder(past), 'reminder.err_past');

      final ok = ReminderDraft(
        title: 'Pay',
        dueDate: DateTime(2026, 12, 21),
        leadDays: 0,
      );
      expect(await c.saveReminder(ok), isNull);
      await settle();
      final r = c.detail!.reminders.single;
      expect(r.remindAt, DateTime(2026, 12, 21, 9));
    },
  );

  test('editing an AI reminder makes it the user\'s', () async {
    final id = await db.papersDao.createPaper(samplePaper());
    final ai = (await db.remindersDao.replaceAiReminders(id, [
      (
        title: 'Due',
        dueDate: DateTime(2027, 1, 30),
        repeat: ReminderRepeat.none,
      ),
    ])).single;
    final c = await make(id);
    final draft = ReminderDraft.fromReminder(ai)..title = 'Pay DESCO';
    expect(await c.saveReminder(draft), isNull);

    // A later AI re-read must not remove it.
    await db.remindersDao.replaceAiReminders(id, const []);
    final kept = (await db.remindersDao.getById(ai.id))!;
    expect(kept.isDeleted, isFalse);
    expect(kept.source, ReminderSource.user);
    expect(kept.title, 'Pay DESCO');
  });

  test('deletePaper tombstones and removes the files', () async {
    final id = await db.papersDao.createPaper(samplePaper());
    final dir = await FileStorageService().createPaperDir(id);
    await File('${dir.path}/page_001.jpg').writeAsBytes([1, 2, 3]);

    final c = await make(id);
    expect(await c.deletePaper(), isTrue);
    expect((await db.papersDao.getPaper(id))!.isDeleted, isTrue);
    expect(await dir.exists(), isFalse);
    await settle();
    expect(c.state.value, isA<EmptyState<Object?>>());
  });
}
