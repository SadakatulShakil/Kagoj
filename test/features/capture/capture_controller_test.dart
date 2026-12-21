import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:kagoj/core/error/app_exception.dart';
import 'package:kagoj/core/services/file_storage_service.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/features/capture/data/capture_repository.dart';
import 'package:kagoj/features/capture/domen/controllers/capture_controller.dart';
import 'package:kagoj/features/capture/models/capture_source.dart';

import '../../database/test_db.dart';
import 'capture_fakes.dart';

void main() {
  late Directory tmp;
  late AppDatabase db;
  late FakeImageProcessor images;
  late FakePickers pickers;
  late List<AppException> notes;
  late List<String> saved;
  late bool discardAnswer;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('kagoj_ctrl_');
    db = openTestDb(TestClock(DateTime(2026, 12, 20)));
    images = FakeImageProcessor();
    pickers = FakePickers();
    notes = [];
    saved = [];
    discardAnswer = false;
  });

  tearDown(() async {
    Get.reset();
    await db.close();
    await tmp.delete(recursive: true);
  });

  CaptureController make([List<CaptureSource> initial = const []]) {
    final c = CaptureController(
      repository: CaptureRepository(
        db: db,
        storage: FileStorageService()..initForTest('${tmp.path}/support'),
        images: images,
        pdfs: FakePdfInspector(),
      ),
      pickers: pickers,
      initialSources: initial,
      onSaved: saved.add,
      notify: notes.add,
      confirmDiscard: () async => discardAnswer,
    );
    c.onInit();
    return c;
  }

  List<CaptureSource> imgs(int n, [String prefix = 'p']) =>
      List.generate(n, (i) => image('$prefix$i'));

  String keyOf(AppException e) => (e as ValidationException).key;

  test('starts with the shared/picked pages', () {
    final c = make(imgs(3));
    expect(c.pages.length, 3);
    expect(c.remaining, 17);
    expect(c.canAddMore, isTrue);
  });

  test('too many images: keeps what fits and explains', () {
    final c = make(imgs(18));
    c.addSources(imgs(5, 'q'));
    expect(c.pages.length, 20);
    expect(c.canAddMore, isFalse);
    expect(keyOf(notes.single), 'capture.too_many_pages');
  });

  test('a PDF cannot be mixed with images', () {
    final c = make(imgs(2));
    c.addSources([pdf('d.pdf')]);
    expect(c.pages.length, 2);
    expect(keyOf(notes.single), 'capture.pdf_alone');

    final p = make([pdf('d.pdf')]);
    expect(p.isPdf, isTrue);
    expect(p.canAddMore, isFalse);
  });

  test(
    'picker results are added; cancel adds nothing; limit passed through',
    () async {
      final c = make(imgs(5));
      pickers.next = imgs(2, 'g');
      await c.addFromGallery();
      expect(c.pages.length, 7);
      expect(pickers.lastMax, 15);

      pickers.next = const [];
      await c.addFromCamera();
      expect(c.pages.length, 7);
      expect(notes, isEmpty);
    },
  );

  test('picker error is reported, not thrown', () async {
    final c = make(imgs(1));
    pickers.error = const SocketException('nope');
    await c.addFromGallery();
    expect(notes.single, isA<NetworkException>());
    expect(c.picking.value, isFalse);
  });

  test('removeAt drops a page', () {
    final c = make(imgs(3));
    c.removeAt(1);
    expect(c.pages.map((p) => p.path), ['p0', 'p2']);
    c.removeAt(9); // ignored
    expect(c.pages.length, 2);
  });

  test('save success → onSaved with the paper id', () async {
    final a = await writeFile(tmp, 'a.jpg', jpegHeader);
    final c = make([image(a)]);
    await c.save();
    expect(saved, hasLength(1));
    expect(await db.papersDao.getPaper(saved.single), isNotNull);
    expect(c.hasUnsaved, isFalse);
    expect(await c.mayLeave(), isTrue);
  });

  test('save failure → error shown, can retry', () async {
    final a = await writeFile(tmp, 'a.jpg', jpegHeader);
    images.failOnCall = 1;
    final c = make([image(a)]);
    await c.save();
    expect(saved, isEmpty);
    expect(notes.single, isA<StorageException>());
    expect(c.saving.value, isFalse);

    images.failOnCall = null;
    await c.save();
    expect(saved, hasLength(1));
  });

  test('leaving with unsaved pages asks first', () async {
    final c = make(imgs(1));
    expect(await c.mayLeave(), isFalse);
    discardAnswer = true;
    expect(await c.mayLeave(), isTrue);
    expect(await make().mayLeave(), isTrue, reason: 'nothing to lose');
  });
}
