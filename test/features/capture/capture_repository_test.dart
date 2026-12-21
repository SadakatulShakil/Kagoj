import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/core/error/app_exception.dart';
import 'package:kagoj/core/services/file_storage_service.dart';
import 'package:kagoj/core/services/image_processor.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/capture/data/capture_repository.dart';
import 'package:kagoj/features/capture/models/capture_source.dart';

import '../../database/test_db.dart';
import 'capture_fakes.dart';

void main() {
  late Directory tmp;
  late Directory inbox;
  late AppDatabase db;
  late FileStorageService storage;
  late FakeImageProcessor images;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('kagoj_capture_');
    inbox = await Directory('${tmp.path}/inbox').create();
    storage = FileStorageService()..initForTest('${tmp.path}/support');
    db = openTestDb(TestClock(DateTime(2026, 12, 20, 10)));
    images = FakeImageProcessor();
  });

  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  CaptureRepository repo({FakePdfInspector? pdfs}) => CaptureRepository(
    db: db,
    storage: storage,
    images: images,
    pdfs: pdfs ?? FakePdfInspector(),
  );

  Future<List<String>> paperDirs() async {
    final dir = Directory('${storage.basePath}/papers');
    if (!await dir.exists()) return [];
    return dir.listSync().map((e) => e.path).toList();
  }

  group('validate', () {
    String keyOf(List<CaptureSource> s) {
      try {
        CaptureRepository.validate(s);
        return 'ok';
      } on ValidationException catch (e) {
        return e.key;
      }
    }

    test('rules', () {
      expect(keyOf([]), 'capture.empty');
      expect(keyOf([image('a')]), 'ok');
      expect(keyOf(List.generate(20, (i) => image('$i'))), 'ok');
      expect(
        keyOf(List.generate(21, (i) => image('$i'))),
        'capture.too_many_pages',
      );
      expect(keyOf([pdf('d')]), 'ok');
      expect(keyOf([pdf('d'), image('a')]), 'capture.pdf_alone');
      expect(keyOf([pdf('d'), pdf('e')]), 'capture.pdf_alone');
      expect(
        keyOf([pdf('d', sizeBytes: CaptureLimits.maxPdfBytes + 1)]),
        'capture.pdf_too_large',
      );
      expect(
        keyOf([
          const CaptureSource(
            path: 'v.mp4',
            mimeType: 'video/mp4',
            origin: CaptureOrigin.share,
          ),
        ]),
        'capture.unsupported',
      );
    });

    test('limit messages carry the number', () {
      try {
        CaptureRepository.validate(List.generate(21, (i) => image('$i')));
        fail('should throw');
      } on ValidationException catch (e) {
        expect(e.messageParams, {'max': '20'});
      }
    });
  });

  test('images → pages + thumbnail, paper row and AI job', () async {
    final a = await writeFile(inbox, 'a.jpg', jpegHeader);
    final b = await writeFile(inbox, 'b.jpg', jpegHeader);

    final result = await repo().savePaper([image(a), image(b)]);
    final id = result.getOrThrow();

    final paper = (await db.papersDao.getPaper(id))!;
    expect(paper.filePath, FileStorageService.pageRel(id, 1));
    expect(paper.thumbPath, FileStorageService.thumbRel(id));
    expect(paper.mimeType, 'image/jpeg');
    expect(paper.pageCount, 2);
    expect(paper.aiStatus, AiStatus.pending);
    expect(paper.type, PaperType.other);
    expect(paper.filePath.startsWith('/'), isFalse, reason: 'relative path');

    expect(
      await storage.file(FileStorageService.pageRel(id, 1)).exists(),
      isTrue,
    );
    expect(
      await storage.file(FileStorageService.pageRel(id, 2)).exists(),
      isTrue,
    );
    expect(
      await storage.file(FileStorageService.thumbRel(id)).exists(),
      isTrue,
    );
    expect(FileStorageService.pageRel(id, 2), endsWith('page_002.jpg'));

    // Stored copy at 2048, thumbnail made from the stored page 1 at 400.
    expect(images.calls.map((c) => c.$3), [2048, 2048, 400]);
    expect(
      images.calls.last.$1,
      storage.absolute(FileStorageService.pageRel(id, 1)),
    );

    final job = await db.aiJobsDao.getForPaper(id);
    expect(job, isNotNull);
    expect(job!.status, AiStatus.pending);
  });

  test('a PDF is copied as-is with its page count', () async {
    final d = await writeFile(inbox, 'doc.pdf', pdfHeader);
    final id = (await repo(
      pdfs: FakePdfInspector(pages: 7),
    ).savePaper([pdf(d)])).getOrThrow();

    final paper = (await db.papersDao.getPaper(id))!;
    expect(paper.filePath, FileStorageService.pdfRel(id));
    expect(paper.mimeType, 'application/pdf');
    expect(paper.pageCount, 7);
    expect(paper.thumbPath, FileStorageService.thumbRel(id));
    expect(
      await storage.file(FileStorageService.pdfRel(id)).readAsBytes(),
      pdfHeader,
    );
    expect(images.calls, isEmpty);
  });

  test('a PDF whose thumbnail fails is still saved', () async {
    final d = await writeFile(inbox, 'doc.pdf', pdfHeader);
    final id = (await repo(
      pdfs: FakePdfInspector(thumbFails: true),
    ).savePaper([pdf(d)])).getOrThrow();
    expect((await db.papersDao.getPaper(id))!.thumbPath, isNull);
  });

  test('unreadable PDF → validation error, nothing left behind', () async {
    final d = await writeFile(inbox, 'doc.pdf', pdfHeader);
    final result = await repo(
      pdfs: FakePdfInspector(unreadable: true),
    ).savePaper([pdf(d)]);
    expect(result.errorOrNull, isA<ValidationException>());
    expect(
      (result.errorOrNull! as ValidationException).key,
      'capture.pdf_unreadable',
    );
    expect(await db.papersDao.getPapers(), isEmpty);
    expect(await paperDirs(), isEmpty);
  });

  test('failure mid-way removes the folder and creates no row', () async {
    final a = await writeFile(inbox, 'a.jpg', jpegHeader);
    final b = await writeFile(inbox, 'b.jpg', jpegHeader);
    images.failOnCall = 2;

    final result = await repo().savePaper([image(a), image(b)]);
    expect(result.errorOrNull, isA<StorageException>());
    expect(await db.papersDao.getPapers(), isEmpty);
    expect(await paperDirs(), isEmpty);
  });

  test('invalid input fails before touching disk', () async {
    final result = await repo().savePaper(
      List.generate(21, (i) => image('$i')),
    );
    expect(result.errorOrNull, isA<ValidationException>());
    expect(images.calls, isEmpty);
    expect(await paperDirs(), isEmpty);
  });

  test('CaptureSource.fromFile sniffs type from content', () async {
    final noExt = await writeFile(inbox, 'IMG-WA0001', jpegHeader);
    final pdfNoExt = await writeFile(inbox, 'shared', pdfHeader);
    final s1 = await CaptureSource.fromFile(noExt, CaptureOrigin.share);
    final s2 = await CaptureSource.fromFile(pdfNoExt, CaptureOrigin.share);
    expect(s1.mimeType, 'image/jpeg');
    expect(s1.sizeBytes, jpegHeader.length);
    expect(s2.isPdf, isTrue);
    final missing = await CaptureSource.fromFile(
      '${inbox.path}/nope',
      CaptureOrigin.share,
    );
    expect(missing.isSupported, isFalse);
  });

  test('minSideFor caps the long side and never upscales', () {
    expect(ImageProcessor.minSideFor(4000, 3000, 2048), 1536);
    expect(ImageProcessor.minSideFor(3000, 4000, 2048), 1536);
    expect(ImageProcessor.minSideFor(1600, 1200, 2048), 1200);
    expect(ImageProcessor.minSideFor(4000, 3000, 400), 300);
  });
}
