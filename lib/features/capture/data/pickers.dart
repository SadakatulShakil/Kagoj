import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/security/app_lock_service.dart';
import '../data/capture_repository.dart';
import '../models/capture_source.dart';

/// Wraps the platform pickers. A cancelled pick returns an empty list (not an
/// error). Subclass in tests.
class CapturePickers {
  CapturePickers({ImagePicker? imagePicker, this.onScannerFallback})
    : _imagePicker = imagePicker ?? ImagePicker();

  final ImagePicker _imagePicker;

  /// Called when the ML Kit scanner can't start and the plain camera is used
  /// instead (e.g. no Google Play services) — lets the UI explain why.
  final VoidCallback? onScannerFallback;

  /// Android: ML Kit document scanner (edge detection, auto-crop, multi-page;
  /// runs in Play services, so no camera permission). Elsewhere, or if it
  /// fails to start: the system camera.
  Future<List<CaptureSource>> scan({
    int maxPages = CaptureLimits.maxPages,
  }) async {
    if (!Platform.isAndroid) return camera();
    final scanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormats: const {DocumentFormat.jpeg},
        pageLimit: max(1, maxPages),
        mode: ScannerMode.full,
        isGalleryImport: false,
      ),
    );
    try {
      final result = await AppLockService.away(scanner.scanDocument);
      final images = result.images ?? const <String>[];
      return Future.wait(
        images.map((p) => CaptureSource.fromFile(p, CaptureOrigin.scan)),
      );
    } on PlatformException catch (e) {
      if (_isCancel(e)) return const [];
      debugPrint('Document scanner failed, falling back to camera: $e');
      onScannerFallback?.call();
      return camera();
    } finally {
      await scanner.close();
    }
  }

  /// One photo from the system camera.
  Future<List<CaptureSource>> camera() async {
    final shot = await AppLockService.away(
      () => _imagePicker.pickImage(source: ImageSource.camera),
    );
    if (shot == null) return const [];
    return [await CaptureSource.fromFile(shot.path, CaptureOrigin.camera)];
  }

  /// Several photos via the Android photo picker (no storage permission).
  Future<List<CaptureSource>> gallery({
    int maxPages = CaptureLimits.maxPages,
  }) async {
    final picked = await AppLockService.away(
      () => _imagePicker.pickMultiImage(
        // image_picker requires limit ≥ 2 when set.
        limit: max(2, maxPages),
      ),
    );
    return Future.wait(
      picked.map((x) => CaptureSource.fromFile(x.path, CaptureOrigin.gallery)),
    );
  }

  /// One PDF.
  Future<List<CaptureSource>> pdf() async {
    final result = await AppLockService.away(
      () => FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      ),
    );
    final path = result?.files.single.path;
    if (path == null) return const [];
    return [await CaptureSource.fromFile(path, CaptureOrigin.pdf)];
  }

  static bool _isCancel(PlatformException e) =>
      (e.message ?? '').toLowerCase().contains('cancel');
}
