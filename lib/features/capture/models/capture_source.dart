import 'dart:io';

import 'package:mime/mime.dart';

/// Where a page came from (analytics / UX only — handling is by mime type).
enum CaptureOrigin { scan, camera, gallery, pdf, share }

/// One picked file waiting to be saved as (part of) a paper.
class CaptureSource {
  const CaptureSource({
    required this.path,
    required this.mimeType,
    required this.origin,
    this.sizeBytes = 0,
  });

  final String path;
  final String mimeType;
  final CaptureOrigin origin;
  final int sizeBytes;

  bool get isPdf => mimeType == 'application/pdf';
  bool get isImage => mimeType.startsWith('image/');
  bool get isSupported => isPdf || isImage;

  /// Builds a source from a file on disk, sniffing the type from its first
  /// bytes — shared files (WhatsApp etc.) often have no or a wrong extension.
  static Future<CaptureSource> fromFile(
    String path,
    CaptureOrigin origin,
  ) async {
    final file = File(path);
    var size = 0;
    List<int>? header;
    try {
      size = await file.length();
      final raf = await file.open();
      try {
        header = await raf.read(defaultMagicNumbersMaxLength);
      } finally {
        await raf.close();
      }
    } catch (_) {
      // Unreadable file: keep going; validation reports it as unsupported.
    }
    final mime =
        lookupMimeType(path, headerBytes: header) ?? 'application/octet-stream';
    return CaptureSource(
      path: path,
      mimeType: mime,
      origin: origin,
      sizeBytes: size,
    );
  }

  @override
  String toString() => 'CaptureSource($origin, $mimeType, $path)';
}
