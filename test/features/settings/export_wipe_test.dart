import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/core/services/file_storage_service.dart';
import 'package:kagoj/core/services/user_pref_service.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/settings/data/data_wipe_service.dart';
import 'package:kagoj/features/settings/data/export_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../database/test_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestClock clock;
  late AppDatabase db;
  late Directory base;
  late Directory temp;
  final files = FileStorageService();

  setUp(() async {
    clock = TestClock(DateTime(2026, 12, 23, 10));
    db = openTestDb(clock);
    base = await Directory.systemTemp.createTemp('kagoj_base');
    temp = await Directory.systemTemp.createTemp('kagoj_tmp');
    files.initForTest(base.path);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    UserPrefService().resetForTest();
    await UserPrefService().init();
  });

  tearDown(() async {
    await db.close();
    await base.delete(recursive: true);
    await temp.delete(recursive: true);
  });

  Future<String> paper(
    String title, {
    int pages = 1,
    PaperType type = PaperType.bill,
    int? poisha,
    List<PaperFieldsCompanion> fields = const [],
  }) async {
    clock.advance(const Duration(minutes: 1));
    final id = await db.papersDao.createPaper(
      samplePaper(title: title, type: type).copyWith(
        amountPoisha: Value(poisha),
        documentDate: Value(DateTime(2026, 12, 1)),
      ),
      fields: fields,
    );
    await files.createPaperDir(id);
    for (var i = 1; i <= pages; i++) {
      await files.file(FileStorageService.pageRel(id, i)).writeAsBytes([i]);
    }
    await files.file(FileStorageService.thumbRel(id)).writeAsBytes([0]);
    return id;
  }

  ExportService exporter() => ExportService(
    db: db,
    files: files,
    tempDir: () async => temp,
    clock: () => clock.now,
  );

  test(
    'ZIP: README, CSV (BOM, Bangla), JSON, originals — no thumbnails',
    () async {
      final a = await paper(
        'ডেসকো বিল',
        pages: 2,
        poisha: 125050,
        fields: [sampleField('account', 'হিসাব নং', '12,34')],
      );
      await paper('=cmd|evil', type: PaperType.other);
      await db.remindersDao.upsert(
        RemindersCompanion(
          paperId: Value(a),
          title: const Value('বিল দিন'),
          dueAt: Value(DateTime(2026, 12, 28)),
          remindAt: Value(DateTime(2026, 12, 25, 9)),
        ),
      );
      final deleted = await paper('gone');
      await db.papersDao.softDelete(deleted);
      // A paper whose files are missing still exports its details.
      final c = await paper('no files');
      await Directory(
        files.absolute(FileStorageService.paperDirRel(c)),
      ).delete(recursive: true);

      final progress = <int>[];
      final result = await exporter().export(
        onProgress: (d, t) => progress.add(d),
      );
      expect(result.papers, 3);
      expect(result.files, 3); // a: 2 pages, b: 1.
      expect(result.missingFiles, 1);
      expect(progress.last, 3);

      final zip = ZipDecoder().decodeBytes(await result.file.readAsBytes());
      final names = zip.files.map((f) => f.name).toList();
      final root = names.first.split('/').first;
      expect(root, startsWith('kagoj_export_2026-12-23_'));
      expect(names, contains('$root/README.txt'));
      expect(names, contains('$root/papers/001_ডেসকো বিল/page_001.jpg'));
      expect(names, contains('$root/papers/001_ডেসকো বিল/page_002.jpg'));
      expect(names, contains('$root/papers/002_=cmd evil/page_001.jpg'));
      expect(names.where((n) => n.endsWith('thumb.jpg')), isEmpty);
      expect(names.where((n) => n.contains('gone')), isEmpty);

      final csvBytes = zip.findFile('$root/papers.csv')!.content;
      expect(csvBytes.take(3), [0xEF, 0xBB, 0xBF], reason: 'BOM for Excel');
      final lines = utf8.decode(csvBytes.skip(3).toList()).split('\r\n');
      expect(lines, hasLength(4));
      expect(lines[0], startsWith('শিরোনাম,ধরন'));
      expect(lines[1], contains('ডেসকো বিল,বিল,'));
      expect(lines[1], contains('2026-12-01,1250.50,BDT'));
      expect(lines[1], contains('"হিসাব নং: 12,34"'));
      expect(
        lines[2],
        startsWith("'=cmd|evil"),
        reason: 'no formula injection',
      );

      final json =
          jsonDecode(utf8.decode(zip.findFile('$root/papers.json')!.content))
              as Map<String, dynamic>;
      final papers = json['papers'] as List;
      expect(papers, hasLength(3));
      final first = papers.first as Map<String, dynamic>;
      expect(first['amount'], 1250.5);
      expect((first['reminders'] as List).single['title'], 'বিল দিন');
      expect((first['fields'] as List).single['value'], '12,34');
    },
  );

  test('a new export removes the old ZIPs', () async {
    await paper('one');
    final first = await exporter().export();
    clock.advance(const Duration(minutes: 5));
    final second = await exporter().export();
    expect(await first.file.exists(), isFalse);
    expect(await second.file.exists(), isTrue);
  });

  test('English headers and an empty vault', () async {
    final r = await exporter().export(lang: 'en');
    expect(r.papers, 0);
    final zip = ZipDecoder().decodeBytes(await r.file.readAsBytes());
    final bytes = zip.files
        .firstWhere((f) => f.name.endsWith('papers.csv'))
        .content;
    expect(
      utf8.decode(bytes.skip(3).toList()),
      startsWith('Title,Type,Issuer'),
    );
  });

  test('folder names are safe', () {
    expect(ExportService.safeName('a/b\\c:d*?"<>|'), 'a b c d');
    expect(ExportService.safeName('   '), 'paper');
    expect(ExportService.safeName('ক' * 60).length, 40);
    expect(ExportService.csvCell('a"b'), '"a""b"');
    expect(ExportService.csvCell('+880'), "'+880");
  });

  test(
    'delete all: rows, search index, files, PIN, prefs; hooks run',
    () async {
      final id = await paper(
        'বিদ্যুৎ বিল',
        fields: [sampleField('k', 'l', 'v')],
      );
      await db.aiJobsDao.enqueue(id);
      await db.remindersDao.upsert(
        RemindersCompanion(
          title: const Value('x'),
          dueAt: Value(DateTime(2027)),
          remindAt: Value(DateTime(2027)),
        ),
      );
      expect(await db.papersDao.watchSearch('বিদ্যুৎ').first, hasLength(1));
      await File(p(temp, 'kagoj_export_x.zip')).writeAsString('zip');
      await UserPrefService().writeSecure(UserPrefService.lockPinKey, 'hash');
      await UserPrefService().setLockEnabled(true);
      await UserPrefService().setOnboarded(true);

      final hooks = <String>[];
      await DataWipeService(
        db: db,
        files: files,
        prefs: UserPrefService(),
        tempDir: () async => temp,
        afterWipe: [
          () async => hooks.add('lock'),
          () async => hooks.add('sync'),
        ],
      ).wipeAll();

      expect(await db.select(db.papers).get(), isEmpty);
      expect(await db.select(db.paperFields).get(), isEmpty);
      expect(await db.select(db.reminders).get(), isEmpty);
      expect(await db.select(db.aiJobs).get(), isEmpty);
      expect(await db.select(db.quotaLedger).get(), isEmpty);
      final fts = await db
          .customSelect('SELECT count(*) AS n FROM papers_fts')
          .getSingle();
      expect(fts.read<int>('n'), 0);
      expect(
        await Directory(
          files.absolute(FileStorageService.papersFolder),
        ).exists(),
        isFalse,
      );
      expect(await temp.list().isEmpty, isTrue);
      expect(
        await UserPrefService().readSecure(UserPrefService.lockPinKey),
        isNull,
      );
      expect(UserPrefService().lockEnabled, isFalse);
      expect(UserPrefService().hasOnboarded, isFalse);
      expect(hooks, ['lock', 'sync']);

      // The database keeps working afterwards.
      await paper('new start');
      expect(await db.select(db.papers).get(), hasLength(1));
    },
  );

  test(
    'a failing step does not stop the rest; the error is reported',
    () async {
      await UserPrefService().setOnboarded(true);
      final hooks = <String>[];
      final wipe = DataWipeService(
        db: db,
        files: files,
        prefs: UserPrefService(),
        tempDir: () async => throw const FileSystemException('busy'),
        afterWipe: [() async => hooks.add('after')],
      );
      await expectLater(wipe.wipeAll(), throwsA(isA<FileSystemException>()));
      expect(UserPrefService().hasOnboarded, isFalse);
      expect(hooks, ['after']);
    },
  );
}

String p(Directory d, String name) => '${d.path}/$name';
