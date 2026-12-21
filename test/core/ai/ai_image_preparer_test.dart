import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/core/ai/ai_image_preparer.dart';
import 'package:kagoj/core/error/app_exception.dart';
import 'package:kagoj/core/services/image_processor.dart';

/// Writes a file whose size depends on quality, so the step-down is testable.
class _SizedProcessor extends ImageProcessor {
  _SizedProcessor(this.bytesPerQuality);
  final int bytesPerQuality;
  final qualities = <int>[];
  final longSides = <int>[];

  @override
  Future<void> compressTo(
    String source,
    String dest, {
    required int longSide,
    required int quality,
  }) async {
    qualities.add(quality);
    longSides.add(longSide);
    await File(dest).writeAsBytes(List.filled(quality * bytesPerQuality, 1));
  }
}

class _FakePdf extends PdfInspector {
  final rendered = <String>[];
  @override
  Future<void> renderThumbnail(
    String path,
    String dest, {
    required int longSide,
  }) async {
    rendered.add(path);
    await File(dest).writeAsBytes([1, 2, 3]);
  }
}

void main() {
  late Directory tmp;
  late String page;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('prep_test');
    page = '${tmp.path}/page_001.jpg';
    await File(page).writeAsBytes([0xFF, 0xD8, 0xFF]);
  });
  tearDown(() => tmp.delete(recursive: true));

  test('stops at the first quality under the target', () async {
    final proc = _SizedProcessor(1000); // q80 → 80 KB, q70 → 70 KB …
    final images = await AiImagePreparer(
      images: proc,
    ).prepare([page], workDir: tmp, targetBytes: 72 * 1000);
    expect(proc.qualities, [80, 70]);
    expect(proc.longSides, everyElement(1024));
    expect(images.single.bytes.length, 70 * 1000);
  });

  test('keeps the smallest try when nothing fits', () async {
    final proc = _SizedProcessor(10000);
    final images = await AiImagePreparer(
      images: proc,
    ).prepare([page], workDir: tmp, targetBytes: 1);
    expect(proc.qualities, AiImagePreparer.qualitySteps);
    expect(images.single.bytes.length, 50 * 10000);
  });

  test('renders PDF page 1 first, sends at most maxPages, cleans up', () async {
    final pdfPath = '${tmp.path}/document.pdf';
    await File(pdfPath).writeAsBytes([0x25, 0x50]);
    final pdf = _FakePdf();
    final images = await AiImagePreparer(
      images: _SizedProcessor(1),
      pdfs: pdf,
    ).prepare([pdfPath, page], workDir: tmp);
    expect(pdf.rendered, [pdfPath]);
    expect(images, hasLength(1));
    final leftovers = tmp.listSync().where((e) => e.path.contains('ai_'));
    expect(leftovers, isEmpty);
  });

  test('no pages → ValidationException', () async {
    expect(
      () => const AiImagePreparer().prepare([], workDir: tmp),
      throwsA(isA<ValidationException>()),
    );
  });
}
