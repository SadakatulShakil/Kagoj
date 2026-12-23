import 'dart:convert';

import 'package:intl/intl.dart';

import '../../../core/ai/ai_client.dart';
import '../../../database/app_database.dart';
import '../../../database/enums.dart';
import '../../reminders/models/agenda.dart';
import '../models/ask_query.dart';
import 'local_answerer.dart';

/// Picks what the AI may see for a question: at most [maxPapers] papers
/// (the ones the question names, else the newest), as text only.
///
/// Never sent: images, files, OCR text, prescriptions. ID-like values (NID,
/// account, card, phone, passport …) are masked to their last 4 characters.
class AskContextBuilder {
  AskContextBuilder({required this.db, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final DateTime Function() _clock;

  static const maxPapers = 8;
  static const maxFieldsPerPaper = 20;

  /// Kept under the Worker's MAX_ASK_BODY_BYTES (16 KB) with the question.
  static const maxBytes = 12 * 1024;

  static final _ymd = DateFormat('yyyy-MM-dd');

  static final _sensitive = RegExp(
    'nid|national|id_number|passport|account|acc_no|card|tin|bank|birth|pin|'
    'password|এনআইডি|পরিচয়|পাসপোর্ট|অ্যাকাউন্ট|একাউন্ট|হিসাব|কার্ড|জন্ম',
  );

  Future<List<AiAskPaper>> build(AskQuery q) async {
    final local = LocalAnswerer(db: db, lang: 'en', clock: _clock);
    final picked = <String, Paper>{};
    void addAll(Iterable<Paper> ps) {
      for (final p in ps) {
        if (p.type == PaperType.prescription) continue; // Store/find only.
        if (picked.length < maxPapers) picked.putIfAbsent(p.id, () => p);
      }
    }

    addAll(await local.candidates(q));
    if (q.terms.isNotEmpty && q.type != null) {
      addAll(await db.papersDao.getPapers(type: q.type));
    }
    if (picked.isEmpty) addAll(await db.papersDao.getPapers());

    final now = _clock();
    final fields = await db.papersDao.fieldsFor(picked.keys);
    final reminders = <String, List<(String, DateTime)>>{};
    for (final row in await db.remindersDao.activeWithPapers()) {
      final id = row.reminder.paperId;
      if (id == null || !picked.containsKey(id)) continue;
      (reminders[id] ??= []).add((
        row.reminder.title,
        Agenda.effectiveDue(row, now),
      ));
    }

    final out = [
      for (final p in picked.values)
        _paper(p, fields[p.id] ?? const [], reminders[p.id] ?? const []),
    ];
    // Drop the least relevant (last) papers until it fits.
    while (out.length > 1 && _size(out) > maxBytes) {
      out.removeLast();
    }
    return out;
  }

  AiAskPaper _paper(
    Paper p,
    List<PaperField> fields,
    List<(String, DateTime)> reminders,
  ) {
    final out = <AiAskField>[
      for (final f in fields)
        AiAskField(
          label: _cut(f.label, 80),
          value: _cut(_maskIfNeeded(p, f), 200),
          valueType: f.valueType,
        ),
    ];
    final hasAmount = fields.any((f) => f.valueType == FieldValueType.amount);
    if (!hasAmount && p.amountPoisha != null) {
      out.add(
        AiAskField(
          label: 'amount',
          value: (p.amountPoisha! / 100).toStringAsFixed(2),
          valueType: FieldValueType.amount,
        ),
      );
    }
    for (final (title, due) in reminders) {
      out.add(
        AiAskField(
          label: _cut('reminder: $title', 80),
          value: _ymd.format(due),
          valueType: FieldValueType.date,
        ),
      );
    }
    return AiAskPaper(
      id: p.id,
      type: p.type,
      title: _cut(p.title, 120),
      date: _ymd.format(p.documentDate ?? p.createdAt),
      fields: out.take(maxFieldsPerPaper).toList(),
    );
  }

  static String _maskIfNeeded(Paper p, PaperField f) {
    final sensitive =
        f.valueType == FieldValueType.idNumber ||
        f.valueType == FieldValueType.phone ||
        (p.type == PaperType.nid && f.valueType == FieldValueType.number) ||
        _sensitive.hasMatch('${f.key} ${f.label}'.toLowerCase());
    return sensitive ? mask(f.value) : f.value;
  }

  /// `1234567890` → `••••7890`; short values are hidden entirely.
  static String mask(String value) {
    final chars = value.replaceAll(RegExp(r'\s'), '');
    if (chars.length <= 4) return '••••';
    return '••••${chars.substring(chars.length - 4)}';
  }

  static String _cut(String s, int max) {
    final t = s.trim();
    return t.length <= max ? t : t.substring(0, max);
  }

  static int _size(List<AiAskPaper> papers) =>
      utf8.encode(jsonEncode([for (final p in papers) p.toJson()])).length;
}
