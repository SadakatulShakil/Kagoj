import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/error/result.dart';
import '../../../core/services/file_storage_service.dart';
import '../../../core/services/image_processor.dart';
import '../../../database/app_database.dart';
import '../models/capture_source.dart';

/// Capture rules in one place.
abstract final class CaptureLimits {
  static const int maxPages = 20;

  /// Storage/viewing cap. AI reads a rendered page, not the PDF itself.
  static const int maxPdfMb = 20;
  static const int maxPdfBytes = maxPdfMb * 1024 * 1024;

  /// Stored copy for viewing/zooming (phase 7). The ~1024px AI copy is made
  /// at send time (phase 5).
  static const int storeLongSide = 2048;
  static const int storeQuality = 85;

  static const int thumbLongSide = 400;
  static const int thumbQuality = 75;
}

/// Turns picked files into a saved paper: validate → write files → paper row
/// + AI job. All-or-nothing: on any failure the paper's folder is removed and
/// no row survives. Never touches the network.
class CaptureRepository {
  CaptureRepository({
    required AppDatabase db,
    FileStorageService? storage,
    ImageProcessor images = const ImageProcessor(),
    PdfInspector pdfs = const PdfInspector(),
    Uuid uuid = const Uuid(),
  }) : _db = db,
       _storage = storage ?? FileStorageService(),
       _images = images,
       _pdfs = pdfs,
       _uuid = uuid;

  final AppDatabase _db;
  final FileStorageService _storage;
  final ImageProcessor _images;
  final PdfInspector _pdfs;
  final Uuid _uuid;

  /// Throws [ValidationException] when [sources] can't form one paper.
  /// Also used by the controller to check a pick before adding it.
  static void validate(List<CaptureSource> sources) {
    if (sources.isEmpty) throw const ValidationException('capture.empty');
    if (sources.any((s) => !s.isSupported)) {
      throw const ValidationException('capture.unsupported');
    }
    final pdfCount = sources.where((s) => s.isPdf).length;
    if (pdfCount > 0 && sources.length > 1) {
      throw const ValidationException('capture.pdf_alone');
    }
    if (pdfCount == 1 && sources.single.sizeBytes > CaptureLimits.maxPdfBytes) {
      throw const ValidationException(
        'capture.pdf_too_large',
        params: {'max': '${CaptureLimits.maxPdfMb}'},
      );
    }
    if (sources.length > CaptureLimits.maxPages) {
      throw const ValidationException(
        'capture.too_many_pages',
        params: {'max': '${CaptureLimits.maxPages}'},
      );
    }
  }

  /// Saves [sources] as one paper and queues it for AI reading.
  /// Returns the new paper id.
  Future<Result<String>> savePaper(List<CaptureSource> sources) {
    return Result.guard(() async {
      validate(sources);
      final id = _uuid.v4();
      await _storage.createPaperDir(id);
      try {
        // validate() guarantees a PDF is always alone.
        final saved = sources.first.isPdf
            ? await _writePdf(id, sources.first)
            : await _writeImages(id, sources);

        await _db.transaction(() async {
          await _db.papersDao.createPaper(
            PapersCompanion(
              id: Value(id),
              filePath: Value(saved.filePath),
              thumbPath: Value(saved.thumbPath),
              mimeType: Value(saved.mimeType),
              pageCount: Value(saved.pageCount),
            ),
          );
          await _db.aiJobsDao.enqueue(id);
        });
        return id;
      } catch (_) {
        // Best effort: don't let cleanup failure hide the real error.
        try {
          await _storage.deletePaperDir(id);
        } catch (_) {}
        rethrow;
      }
    });
  }

  Future<_SavedFiles> _writeImages(
    String id,
    List<CaptureSource> sources,
  ) async {
    for (var i = 0; i < sources.length; i++) {
      await _images.compressTo(
        sources[i].path,
        _storage.absolute(FileStorageService.pageRel(id, i + 1)),
        longSide: CaptureLimits.storeLongSide,
        quality: CaptureLimits.storeQuality,
      );
    }
    final firstPage = FileStorageService.pageRel(id, 1);
    final thumb = FileStorageService.thumbRel(id);
    await _images.compressTo(
      _storage.absolute(firstPage),
      _storage.absolute(thumb),
      longSide: CaptureLimits.thumbLongSide,
      quality: CaptureLimits.thumbQuality,
    );
    return _SavedFiles(
      filePath: firstPage,
      thumbPath: thumb,
      mimeType: 'image/jpeg',
      pageCount: sources.length,
    );
  }

  Future<_SavedFiles> _writePdf(String id, CaptureSource source) async {
    final pdf = FileStorageService.pdfRel(id);
    final thumb = FileStorageService.thumbRel(id);
    // Count pages first: rejects encrypted/corrupt files before copying.
    final pages = await _pdfs.pageCount(source.path);
    await File(source.path).copy(_storage.absolute(pdf));
    String? thumbPath = thumb;
    try {
      await _pdfs.renderThumbnail(
        _storage.absolute(pdf),
        _storage.absolute(thumb),
        longSide: CaptureLimits.thumbLongSide,
      );
    } catch (_) {
      thumbPath = null; // A missing thumbnail must not lose the paper.
    }
    return _SavedFiles(
      filePath: pdf,
      thumbPath: thumbPath,
      mimeType: 'application/pdf',
      pageCount: pages,
    );
  }
}

class _SavedFiles {
  const _SavedFiles({
    required this.filePath,
    required this.thumbPath,
    required this.mimeType,
    required this.pageCount,
  });

  final String filePath;
  final String? thumbPath;
  final String mimeType;
  final int pageCount;
}
