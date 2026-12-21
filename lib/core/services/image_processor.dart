import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:pdfx/pdfx.dart';

import '../error/app_exception.dart';

/// Image compression + thumbnails. Subclass in tests to avoid native code.
class ImageProcessor {
  const ImageProcessor();

  /// Writes a JPEG of [source] to [dest] whose *long* side is at most
  /// [longSide] px (never upscaled), EXIF rotation applied, metadata dropped.
  Future<void> compressTo(
    String source,
    String dest, {
    required int longSide,
    required int quality,
  }) async {
    final size = await readSize(source);
    // flutter_image_compress keeps both sides ≥ min, so passing the same
    // value for width and height caps the long side regardless of rotation.
    final minSide = size == null
        ? longSide
        : minSideFor(size.$1, size.$2, longSide);
    final out = await FlutterImageCompress.compressAndGetFile(
      source,
      dest,
      minWidth: minSide,
      minHeight: minSide,
      quality: quality,
      format: CompressFormat.jpeg,
      autoCorrectionAngle: true,
      keepExif: false, // strips GPS location etc.
    );
    if (out == null) {
      throw StorageException(
        cause: 'Image compression returned nothing for $source',
      );
    }
  }

  /// The `minWidth`/`minHeight` that makes the long side land on [longSide].
  static int minSideFor(int width, int height, int longSide) {
    final long = max(width, height);
    final short = min(width, height);
    if (long <= longSide) return short; // already small enough: no upscale
    return max(1, (short * longSide / long).round());
  }

  /// Pixel size from the file header, without decoding the whole image.
  /// Null if the format can't be read here (e.g. HEIC on older devices).
  Future<(int, int)?> readSize(String path) async {
    try {
      final buffer = await ui.ImmutableBuffer.fromFilePath(path);
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      final size = (descriptor.width, descriptor.height);
      descriptor.dispose();
      buffer.dispose();
      return size;
    } catch (e) {
      debugPrint('ImageProcessor.readSize($path): $e');
      return null;
    }
  }
}

/// PDF page count + first-page thumbnail. Subclass in tests.
class PdfInspector {
  const PdfInspector();

  /// Throws [ValidationException] (`capture.pdf_unreadable`) for encrypted
  /// or corrupt files.
  Future<int> pageCount(String path) async {
    final doc = await _open(path);
    try {
      return doc.pagesCount;
    } finally {
      await doc.close();
    }
  }

  /// Renders page 1 as a JPEG whose long side is [longSide].
  Future<void> renderThumbnail(
    String path,
    String dest, {
    required int longSide,
  }) async {
    final doc = await _open(path);
    try {
      final page = await doc.getPage(1);
      try {
        final scale = longSide / max(page.width, page.height);
        final image = await page.render(
          width: max(1.0, page.width * scale),
          height: max(1.0, page.height * scale),
          format: PdfPageImageFormat.jpeg,
          backgroundColor: '#FFFFFF',
          quality: 80,
        );
        if (image == null) {
          throw const ValidationException('capture.pdf_unreadable');
        }
        await File(dest).writeAsBytes(image.bytes, flush: true);
      } finally {
        await page.close();
      }
    } finally {
      await doc.close();
    }
  }

  Future<PdfDocument> _open(String path) async {
    try {
      return await PdfDocument.openFile(path);
    } catch (e) {
      throw const ValidationException('capture.pdf_unreadable');
    }
  }
}
