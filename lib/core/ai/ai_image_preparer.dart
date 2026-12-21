import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../error/app_exception.dart';
import '../services/image_processor.dart';
import 'ai_client.dart';

/// Makes the small copy sent for AI reading, at send time (the stored copy
/// stays 2048px for viewing).
///
/// Images: long side [longSide] px, JPEG quality stepped down until the file
/// is at most [targetBytes] (about 150 KB at 1024px). PDFs: page 1 is
/// rendered first — vision models read images, not PDFs.
class AiImagePreparer {
  const AiImagePreparer({
    this.images = const ImageProcessor(),
    this.pdfs = const PdfInspector(),
  });

  final ImageProcessor images;
  final PdfInspector pdfs;

  /// Tried in order; the first result under the target wins, else the last.
  static const qualitySteps = [80, 70, 60, 50];

  /// [pagePaths] are absolute paths of the paper's stored files (JPEG pages
  /// or one PDF). At most [maxPages] are prepared. Temp files go under
  /// [workDir] and are deleted before returning.
  Future<List<AiImage>> prepare(
    List<String> pagePaths, {
    required Directory workDir,
    int longSide = 1024,
    int targetBytes = 150 * 1024,
    int maxPages = 1,
  }) async {
    if (pagePaths.isEmpty) {
      throw const ValidationException('error.ai_rejected');
    }
    final dir = await workDir.createTemp('ai_');
    try {
      final out = <AiImage>[];
      for (final (i, path) in pagePaths.take(maxPages).indexed) {
        var source = path;
        if (p.extension(path).toLowerCase() == '.pdf') {
          source = p.join(dir.path, 'pdf_page_$i.jpg');
          // Render a little larger than needed; compressTo downsizes.
          await pdfs.renderThumbnail(path, source, longSide: longSide);
        }
        out.add(
          AiImage(bytes: await _fit(source, dir, i, longSide, targetBytes)),
        );
      }
      return out;
    } on AppException {
      rethrow;
    } catch (e, s) {
      throw AppException.from(e, s);
    } finally {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    }
  }

  Future<Uint8List> _fit(
    String source,
    Directory dir,
    int index,
    int longSide,
    int targetBytes,
  ) async {
    late Uint8List bytes;
    for (final quality in qualitySteps) {
      final dest = p.join(dir.path, 'ai_${index}_q$quality.jpg');
      await images.compressTo(
        source,
        dest,
        longSide: longSide,
        quality: quality,
      );
      bytes = await File(dest).readAsBytes();
      if (bytes.length <= targetBytes) break;
    }
    return bytes;
  }
}
