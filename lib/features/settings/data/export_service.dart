import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import '../../../core/localization/app_translations.dart';
import '../../../core/services/file_storage_service.dart';
import '../../../database/app_database.dart';

/// Result of one export: the ZIP and what went in.
class ExportResult {
  const ExportResult({
    required this.file,
    required this.papers,
    required this.files,
    required this.missingFiles,
  });

  final File file;
  final int papers;
  final int files;

  /// Files the database names but the phone no longer has (skipped).
  final int missingFiles;
}

/// "Export my data": one ZIP the user owns —
///
/// ```
/// kagoj_export_2026-12-23/
///   README.txt
///   papers.csv          spreadsheet (UTF-8 with BOM so Excel shows Bangla)
///   papers.json         everything: papers, fields, reminders
///   papers/001_<title>/page_001.jpg | document.pdf …
/// ```
/// Not encrypted (it's meant to be opened anywhere) — the UI says so.
/// Numbers and dates are machine-friendly (Western digits, ISO 8601).
class ExportService {
  ExportService({
    required this.db,
    required this.files,
    required this.tempDir,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final FileStorageService files;

  /// Where ZIPs are built (app cache); old exports there are removed.
  final Future<Directory> Function() tempDir;
  final DateTime Function() _clock;

  static const prefix = 'kagoj_export_';

  Future<ExportResult> export({
    String lang = 'bn',
    void Function(int done, int total)? onProgress,
  }) async {
    final dir = await tempDir();
    await cleanOld(dir);
    final now = _clock();
    final stamp = DateFormat('yyyy-MM-dd_HHmm').format(now);
    final root = '$prefix$stamp';
    final zipPath = p.join(dir.path, '$root.zip');

    final papers =
        await (db.select(db.papers)
              ..where((t) => t.isDeleted.equals(false))
              ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
            .get();
    final fields = await db.papersDao.fieldsFor(papers.map((x) => x.id));
    final reminders =
        await (db.select(db.reminders)
              ..where((t) => t.isDeleted.equals(false))
              ..orderBy([(t) => OrderingTerm.asc(t.dueAt)]))
            .get();
    final remindersOf = <String?, List<Reminder>>{};
    for (final r in reminders) {
      (remindersOf[r.paperId] ??= []).add(r);
    }

    final folders = <String, String>{};
    for (final (i, paper) in papers.indexed) {
      folders[paper.id] =
          'papers/${(i + 1).toString().padLeft(3, '0')}_${safeName(paper.title)}';
    }

    final zip = ZipFileEncoder()..create(zipPath, level: ZipFileEncoder.store);
    var added = 0, missing = 0;
    try {
      zip
        ..addArchiveFile(
          ArchiveFile.string('$root/README.txt', _readme(lang, now)),
        )
        ..addArchiveFile(
          ArchiveFile.string(
            '$root/papers.csv',
            '\uFEFF${csv(papers, fields, folders, lang)}',
          ),
        )
        ..addArchiveFile(
          ArchiveFile.string(
            '$root/papers.json',
            const JsonEncoder.withIndent(
              '  ',
            ).convert(_json(papers, fields, remindersOf, folders, now)),
          ),
        );
      for (final (i, paper) in papers.indexed) {
        onProgress?.call(i, papers.length);
        final paperDir = Directory(
          files.absolute(FileStorageService.paperDirRel(paper.id)),
        );
        if (!await paperDir.exists()) {
          missing++;
          continue;
        }
        final entries = await paperDir.list().toList()
          ..sort((a, b) => a.path.compareTo(b.path));
        var any = false;
        for (final e in entries) {
          final name = p.basename(e.path);
          if (e is! File || name == FileStorageService.thumbName) continue;
          await zip.addFile(e, '$root/${folders[paper.id]}/$name');
          added++;
          any = true;
        }
        if (!any) missing++;
      }
      onProgress?.call(papers.length, papers.length);
    } finally {
      await zip.close();
    }
    return ExportResult(
      file: File(zipPath),
      papers: papers.length,
      files: added,
      missingFiles: missing,
    );
  }

  /// Removes ZIPs of earlier exports (not deleted right after sharing: the
  /// receiving app may still be reading them).
  static Future<void> cleanOld(Directory dir) async {
    if (!await dir.exists()) return;
    await for (final e in dir.list()) {
      if (e is File && p.basename(e.path).startsWith(prefix)) {
        try {
          await e.delete();
        } on FileSystemException {
          // In use; next time.
        }
      }
    }
  }

  /// A title as a folder name: no path or reserved characters, ≤ 40 chars.
  static String safeName(String title) {
    final cleaned = title
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return 'paper';
    final chars = cleaned.characters;
    return chars.length <= 40 ? cleaned : chars.take(40).toString().trim();
  }

  static String csv(
    List<Paper> papers,
    Map<String, List<PaperField>> fields,
    Map<String, String> folders,
    String lang,
  ) {
    String t(String key) => AppTranslations.text(lang, key);
    final rows = <List<String>>[
      [
        t('export.col_title'),
        t('export.col_type'),
        t('export.col_issuer'),
        t('export.col_date'),
        t('export.col_amount'),
        t('export.col_currency'),
        t('export.col_favorite'),
        t('export.col_fields'),
        t('export.col_added'),
        t('export.col_folder'),
        'id',
      ],
      for (final x in papers)
        [
          x.title,
          t(x.type.labelKey),
          x.issuer ?? '',
          _isoDate(x.documentDate),
          x.amountPoisha == null
              ? ''
              : (x.amountPoisha! / 100).toStringAsFixed(2),
          x.currency,
          x.isFavorite ? '1' : '',
          [
            for (final f in fields[x.id] ?? const <PaperField>[])
              '${f.label}: ${f.value}',
          ].join('; '),
          _isoDate(x.createdAt),
          folders[x.id] ?? '',
          x.id,
        ],
    ];
    return rows.map((r) => r.map(csvCell).join(',')).join('\r\n');
  }

  static String csvCell(String v) {
    // Formula injection: a leading =,+,-,@ would run in a spreadsheet.
    final safe = RegExp(r'^[=+\-@\t\r]').hasMatch(v) ? "'$v" : v;
    return RegExp(r'[",\r\n]').hasMatch(safe)
        ? '"${safe.replaceAll('"', '""')}"'
        : safe;
  }

  static String _isoDate(DateTime? d) =>
      d == null ? '' : DateFormat('yyyy-MM-dd').format(d);

  Map<String, Object?> _json(
    List<Paper> papers,
    Map<String, List<PaperField>> fields,
    Map<String?, List<Reminder>> remindersOf,
    Map<String, String> folders,
    DateTime now,
  ) {
    Map<String, Object?> reminder(Reminder r) => {
      'title': r.title,
      'dueAt': r.dueAt.toIso8601String(),
      'remindAt': r.remindAt.toIso8601String(),
      'repeat': r.repeat.name,
      'done': r.isDone,
      'source': r.source.name,
    };
    return {
      'app': 'Kagoj',
      'format': 1,
      'exportedAt': now.toIso8601String(),
      'papers': [
        for (final x in papers)
          {
            'id': x.id,
            'type': x.type.name,
            'title': x.title,
            'issuer': x.issuer,
            'documentDate': x.documentDate?.toIso8601String(),
            'amount': x.amountPoisha == null ? null : x.amountPoisha! / 100,
            'currency': x.currency,
            'summary': x.summary,
            'favorite': x.isFavorite,
            'createdAt': x.createdAt.toIso8601String(),
            'updatedAt': x.updatedAt.toIso8601String(),
            'folder': folders[x.id],
            'fields': [
              for (final f in fields[x.id] ?? const <PaperField>[])
                {
                  'key': f.key,
                  'label': f.label,
                  'value': f.value,
                  'type': f.valueType.name,
                  'editedByYou': f.isUserEdited,
                },
            ],
            'reminders': [
              for (final r in remindersOf[x.id] ?? const <Reminder>[])
                reminder(r),
            ],
          },
      ],
      'otherReminders': [
        for (final r in remindersOf[null] ?? const <Reminder>[]) reminder(r),
      ],
    };
  }

  static String _readme(String lang, DateTime now) =>
      '${AppTranslations.text(lang, 'export.readme')}\n\n'
      '${DateFormat('yyyy-MM-dd HH:mm').format(now)}\n';
}
