import 'dart:io';

import 'package:kagoj/core/error/app_exception.dart';
import 'package:kagoj/core/services/image_processor.dart';
import 'package:kagoj/features/capture/data/pickers.dart';
import 'package:kagoj/features/capture/models/capture_source.dart';

/// Minimal JPEG / PDF headers so mime sniffing works on test files.
const jpegHeader = [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46];
final pdfHeader = '%PDF-1.4\n'.codeUnits;

Future<String> writeFile(Directory dir, String name, List<int> bytes) async {
  final f = File('${dir.path}/$name');
  await f.writeAsBytes(bytes);
  return f.path;
}

CaptureSource image(
  String path, {
  CaptureOrigin origin = CaptureOrigin.gallery,
}) => CaptureSource(
  path: path,
  mimeType: 'image/jpeg',
  origin: origin,
  sizeBytes: 10,
);

CaptureSource pdf(String path, {int sizeBytes = 1000}) => CaptureSource(
  path: path,
  mimeType: 'application/pdf',
  origin: CaptureOrigin.pdf,
  sizeBytes: sizeBytes,
);

/// Copies instead of compressing; records calls; can fail on demand.
class FakeImageProcessor extends ImageProcessor {
  final calls = <(String, String, int)>[];
  int? failOnCall;

  @override
  Future<void> compressTo(
    String source,
    String dest, {
    required int longSide,
    required int quality,
  }) async {
    calls.add((source, dest, longSide));
    if (failOnCall == calls.length) {
      throw const FileSystemException('disk full');
    }
    await File(source).copy(dest);
  }
}

class FakePdfInspector extends PdfInspector {
  FakePdfInspector({
    this.pages = 3,
    this.unreadable = false,
    this.thumbFails = false,
  });
  final int pages;
  final bool unreadable;
  final bool thumbFails;

  @override
  Future<int> pageCount(String path) async {
    if (unreadable) throw const ValidationException('capture.pdf_unreadable');
    return pages;
  }

  @override
  Future<void> renderThumbnail(
    String path,
    String dest, {
    required int longSide,
  }) async {
    if (thumbFails) throw StateError('render failed');
    await File(dest).writeAsBytes(jpegHeader);
  }
}

class FakePickers extends CapturePickers {
  FakePickers();
  List<CaptureSource> next = const [];
  Object? error;
  int? lastMax;
  int calls = 0;

  Future<List<CaptureSource>> _answer(int? max) async {
    calls++;
    lastMax = max;
    if (error != null) throw error!;
    return next;
  }

  @override
  Future<List<CaptureSource>> scan({int maxPages = 20}) => _answer(maxPages);

  @override
  Future<List<CaptureSource>> camera() => _answer(null);

  @override
  Future<List<CaptureSource>> gallery({int maxPages = 20}) => _answer(maxPages);

  @override
  Future<List<CaptureSource>> pdf() => _answer(null);
}
