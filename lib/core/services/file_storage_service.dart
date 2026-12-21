import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Where paper files live on the device.
///
/// ```
/// <app support>/papers/<paperId>/page_001.jpg … page_NNN.jpg
/// <app support>/papers/<paperId>/document.pdf
/// <app support>/papers/<paperId>/thumb.jpg
/// ```
/// The database stores paths *relative* to the app-support directory, so they
/// survive a restore onto a new phone (phase 11). App support (not documents):
/// private, not shown in the iOS Files app, excluded from Android auto-backup.
class FileStorageService {
  FileStorageService._internal();
  static final FileStorageService _instance = FileStorageService._internal();
  factory FileStorageService() => _instance;

  static const papersFolder = 'papers';
  static const thumbName = 'thumb.jpg';
  static const pdfName = 'document.pdf';

  String? _basePath;

  /// Resolves the base directory once (in `main`, before `runApp`) so
  /// [absolute] can be synchronous in build methods.
  Future<void> init() async {
    _basePath ??= (await getApplicationSupportDirectory()).path;
  }

  @visibleForTesting
  void initForTest(String basePath) => _basePath = basePath;

  String get basePath {
    final b = _basePath;
    if (b == null) {
      throw StateError('FileStorageService.init() was not awaited');
    }
    return b;
  }

  // ── Relative paths (what the DB stores) ───────────────────────────────────

  static String paperDirRel(String paperId) => p.join(papersFolder, paperId);

  /// 1-based page number → `papers/<id>/page_001.jpg`.
  static String pageRel(String paperId, int page) => p.join(
    paperDirRel(paperId),
    'page_${page.toString().padLeft(3, '0')}.jpg',
  );

  static String pdfRel(String paperId) => p.join(paperDirRel(paperId), pdfName);

  static String thumbRel(String paperId) =>
      p.join(paperDirRel(paperId), thumbName);

  // ── Absolute paths / filesystem ───────────────────────────────────────────

  String absolute(String relativePath) => p.join(basePath, relativePath);

  File file(String relativePath) => File(absolute(relativePath));

  Future<Directory> createPaperDir(String paperId) =>
      Directory(absolute(paperDirRel(paperId))).create(recursive: true);

  /// Removes a paper's folder; missing folders are fine.
  Future<void> deletePaperDir(String paperId) async {
    final dir = Directory(absolute(paperDirRel(paperId)));
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
