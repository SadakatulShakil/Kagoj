import 'package:intl/intl.dart';

import '../../../core/localization/app_translations.dart';
import '../../../core/utils/bangla_number.dart';
import '../../../database/app_database.dart';
import '../../../database/daos/reminders_dao.dart';
import '../../../database/enums.dart';
import '../../reminders/data/reminder_text.dart';
import '../../reminders/models/agenda.dart';
import '../models/ask_answer.dart';
import '../models/ask_query.dart';

/// Answers an [AskQuery] from the phone's database only (works offline, no
/// quota). Returns null when it can't answer with confidence — the screen
/// then offers "Ask AI".
///
/// Pure Dart: strings come from [AppTranslations.text] in [lang].
class LocalAnswerer {
  LocalAnswerer({
    required this.db,
    required this.lang,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final String lang;
  final DateTime Function() _clock;

  static const _maxLines = 5;

  String _t(String key, [Map<String, String> p = const {}]) =>
      AppTranslations.text(lang, key, p);

  String _date(DateTime d) => BanglaNumber.date(d, lang: lang);
  String _taka(int poisha) => BanglaNumber.taka(poisha, lang: lang);
  String _n(int n) => BanglaNumber.number(n, lang: lang);
  String _name(Paper p) =>
      ReminderText(lang).paperName(p) ?? _t('vault.untitled');

  Future<AskAnswer?> answer(AskQuery q) => switch (q.intent) {
    AskIntent.due => _due(q),
    AskIntent.amount => _amount(q),
    AskIntent.total => _total(q),
    AskIntent.upcoming => _upcoming(q),
    AskIntent.number => _number(q),
    AskIntent.find => _find(q),
  };

  /// Papers the question names: full-text matches of its words (any of
  /// them), else every paper of its type. Empty when it names nothing.
  Future<List<Paper>> candidates(AskQuery q, {int limit = 20}) async {
    if (q.terms.isNotEmpty) {
      return db.papersDao.searchAny(q.terms, type: q.type, limit: limit);
    }
    if (q.type != null) {
      return (await db.papersDao.getPapers(type: q.type)).take(limit).toList();
    }
    return const [];
  }

  // ── Due dates ──────────────────────────────────────────────────────────

  static final _dueKey = RegExp(
    'due|expir|valid|last_date|deadline|journey|travel|departure|exam|renew|'
    'until|শেষ|মেয়াদ|যাত্রা|পরীক্ষা',
  );

  Future<AskAnswer?> _due(AskQuery q) async {
    final papers = await candidates(q);
    if (papers.isEmpty) return null;
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    final reminders = await _remindersByPaper(now);
    final fields = await db.papersDao.fieldsFor(papers.map((p) => p.id));

    final hits = <(Paper, DateTime)>[];
    for (final p in papers) {
      final dates = <DateTime>[
        ...?reminders[p.id],
        for (final f in fields[p.id] ?? const <PaperField>[])
          if (f.valueType == FieldValueType.date &&
              _dueKey.hasMatch('${f.key} ${f.label}'.toLowerCase()))
            if (DateTime.tryParse(f.value) case final d?) d,
      ];
      if (dates.isEmpty) continue;
      // The next one from today, else the latest that passed.
      final future = dates.where((d) => !d.isBefore(today)).toList()..sort();
      final past = dates.where((d) => d.isBefore(today)).toList()..sort();
      hits.add((p, future.isNotEmpty ? future.first : past.last));
    }
    if (hits.isEmpty) return null;

    String line((Paper, DateTime) h) {
      final (p, d) = h;
      final day = DateTime(d.year, d.month, d.day);
      final left = day.difference(today).inDays;
      final status = left < 0
          ? _t('ask.a.passed')
          : left == 0
          ? _t('ask.a.today')
          : _t('ask.a.days_left', {'n': _n(left)});
      return _t('ask.a.due', {
        'paper': _name(p),
        'date': _date(d),
        'status': status,
      });
    }

    return _listAnswer(
      [for (final h in hits) line(h)],
      [for (final (p, _) in hits) p],
    );
  }

  Future<Map<String, List<DateTime>>> _remindersByPaper(DateTime now) async {
    final out = <String, List<DateTime>>{};
    for (final row in await db.remindersDao.activeWithPapers()) {
      final id = row.reminder.paperId;
      if (id == null) continue;
      (out[id] ??= []).add(Agenda.effectiveDue(row, now));
    }
    return out;
  }

  // ── Amounts ────────────────────────────────────────────────────────────

  static final _amountKey = RegExp('amount|total|payable|টাকা|মোট|বিল');

  /// The paper's amount (poisha): the column, else an amount field.
  int? _amountOf(Paper p, List<PaperField> fields) {
    if (p.amountPoisha case final a?) return a;
    final amounts = fields.where((f) => f.valueType == FieldValueType.amount);
    final best =
        amounts
            .where((f) => _amountKey.hasMatch('${f.key} ${f.label}'))
            .firstOrNull ??
        amounts.firstOrNull;
    if (best == null) return null;
    final v = double.tryParse(
      BanglaNumber.toWesternDigits(
        best.value,
      ).replaceAll(RegExp(r'[^0-9.]'), ''),
    );
    return v == null ? null : (v * 100).round();
  }

  Future<AskAnswer?> _amount(AskQuery q) async {
    final papers = await candidates(q);
    if (papers.isEmpty) return null;
    final fields = await db.papersDao.fieldsFor(papers.map((p) => p.id));
    final hits = <(Paper, int)>[
      for (final p in papers)
        if (_amountOf(p, fields[p.id] ?? const []) case final a?) (p, a),
    ];
    if (hits.isEmpty) return null;
    return _listAnswer(
      [
        for (final (p, a) in hits)
          _t(p.documentDate == null ? 'ask.a.amount' : 'ask.a.amount_dated', {
            'paper': _name(p),
            'amount': _taka(a),
            if (p.documentDate case final d?) 'date': _date(d),
          }),
      ],
      [for (final (p, _) in hits) p],
    );
  }

  Future<AskAnswer?> _total(AskQuery q) async {
    final papers = q.hasTarget
        ? await candidates(q, limit: 500)
        : await db.papersDao.getPapers();
    final period = q.period;
    final inPeriod = [
      for (final p in papers)
        if (period == null || period.contains(p.documentDate ?? p.createdAt)) p,
    ];
    final fields = await db.papersDao.fieldsFor(inPeriod.map((p) => p.id));
    final hits = <(Paper, int)>[
      for (final p in inPeriod)
        if (_amountOf(p, fields[p.id] ?? const []) case final a?) (p, a),
    ];
    if (hits.isEmpty) return null;
    final sum = hits.fold<int>(0, (s, h) => s + h.$2);
    final params = {'amount': _taka(sum), 'n': _n(hits.length)};
    return AskAnswer(
      text: period == null
          ? _t('ask.a.total_all', params)
          : _t('ask.a.total', {...params, 'period': periodLabel(period)}),
      lines: [
        for (final (p, a) in hits.take(_maxLines))
          _t('ask.a.amount', {'paper': _name(p), 'amount': _taka(a)}),
        if (hits.length > _maxLines)
          _t('ask.a.more', {'n': _n(hits.length - _maxLines)}),
      ],
      papers: [for (final (p, _) in hits.take(_maxLines)) p],
      source: AskSource.local,
    );
  }

  // ── Upcoming reminders ─────────────────────────────────────────────────

  Future<AskAnswer> _upcoming(AskQuery q) async {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    final period =
        q.period ??
        AskPeriod(
          from: today,
          to: today.add(const Duration(days: 8)),
          kind: AskPeriodKind.thisWeek,
        );
    // Overdue ones count when the window starts today.
    final from = period.from.isAfter(today) ? period.from : DateTime(0);
    final named = q.terms.isEmpty
        ? null
        : {for (final p in await candidates(q, limit: 200)) p.id};

    final rows = <(ReminderWithPaper, DateTime)>[];
    for (final row in await db.remindersDao.activeWithPapers()) {
      final paper = row.paper;
      if (q.type != null && paper?.type != q.type) continue;
      if (named != null && !named.contains(paper?.id)) continue;
      final due = Agenda.effectiveDue(row, now);
      if (due.isBefore(from) || !due.isBefore(period.to)) continue;
      rows.add((row, due));
    }
    rows.sort((a, b) => a.$2.compareTo(b.$2));
    final label = periodLabel(period);
    if (rows.isEmpty) {
      return AskAnswer(
        text: _t('ask.a.upcoming_none', {'period': label}),
        source: AskSource.local,
      );
    }
    final text = ReminderText(lang);
    final papers = <String, Paper>{};
    for (final (row, _) in rows.take(_maxLines)) {
      if (row.paper case final p?) papers[p.id] = p;
    }
    return AskAnswer(
      text: _t('ask.a.upcoming', {'period': label, 'n': _n(rows.length)}),
      lines: [
        for (final (row, due) in rows.take(_maxLines))
          _t('ask.a.upcoming_line', {
            'title': text.title(row.reminder, row.paper),
            'date': _date(due),
            'status': due.isBefore(today) ? ' · ${_t('ask.a.passed')}' : '',
          }),
        if (rows.length > _maxLines)
          _t('ask.a.more', {'n': _n(rows.length - _maxLines)}),
      ],
      papers: papers.values.toList(),
      source: AskSource.local,
    );
  }

  // ── Numbers on papers ──────────────────────────────────────────────────

  static final _hints = {
    'account': RegExp('account|acc_no|হিসাব|অ্যাকাউন্ট|একাউন্ট'),
    'meter': RegExp('meter|মিটার'),
    'customer': RegExp('customer|consumer|গ্রাহক|কাস্টমার'),
    'seat': RegExp('seat|সিট|আসন'),
    'pnr': RegExp('pnr|পিএনআর|booking'),
    'phone': RegExp('phone|mobile|ফোন|মোবাইল'),
    'roll': RegExp('roll|রোল'),
    'dag': RegExp('dag|দাগ|khatian|খতিয়ান'),
    'passport': RegExp('passport|পাসপোর্ট'),
    'nid': RegExp('nid|national|id_number|এনআইডি|পরিচয়'),
  };

  bool _matches(String hint, PaperField f) {
    final text = '${f.key} ${f.label}'.toLowerCase();
    return switch (hint) {
      'nid' =>
        f.valueType == FieldValueType.idNumber || _hints['nid']!.hasMatch(text),
      'phone' =>
        f.valueType == FieldValueType.phone || _hints['phone']!.hasMatch(text),
      'number' =>
        f.valueType == FieldValueType.idNumber ||
            f.valueType == FieldValueType.number ||
            RegExp(r'(_no|number|_id)\b|নম্বর').hasMatch(text),
      _ => _hints[hint]?.hasMatch(text) ?? false,
    };
  }

  Future<AskAnswer?> _number(AskQuery q) async {
    final hint = q.numberHint ?? 'number';
    var papers = await candidates(q);
    if (papers.isEmpty && q.type == null && hint == 'nid') {
      papers = await db.papersDao.getPapers(type: PaperType.nid);
    }
    if (papers.isEmpty && !q.hasTarget) {
      papers = (await db.papersDao.getPapers()).take(200).toList();
    }
    if (papers.isEmpty) return null;
    final fields = await db.papersDao.fieldsFor(papers.map((p) => p.id));
    final hits = <(Paper, PaperField)>[
      for (final p in papers)
        for (final f in fields[p.id] ?? const <PaperField>[])
          if (_matches(hint, f)) (p, f),
    ];
    if (hits.isEmpty) return null;
    return _listAnswer(
      [
        for (final (p, f) in hits)
          _t('ask.a.number', {
            'paper': _name(p),
            'label': f.label,
            'value': f.value,
          }),
      ],
      [for (final (p, _) in hits) p],
    );
  }

  // ── Find ───────────────────────────────────────────────────────────────

  Future<AskAnswer?> _find(AskQuery q) async {
    final papers = await candidates(q);
    if (papers.isEmpty) return null;
    return AskAnswer(
      text: _t('ask.a.found', {'n': _n(papers.length)}),
      papers: papers.take(_maxLines * 2).toList(),
      source: AskSource.local,
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────

  /// One hit → it is the answer; several → "N papers" + lines.
  AskAnswer _listAnswer(List<String> lines, List<Paper> papers) {
    final unique = {for (final p in papers) p.id: p}.values.toList();
    if (lines.length == 1) {
      return AskAnswer(
        text: lines.single,
        papers: unique,
        source: AskSource.local,
      );
    }
    return AskAnswer(
      text: _t('ask.a.found', {'n': _n(unique.length)}),
      lines: [
        ...lines.take(_maxLines),
        if (lines.length > _maxLines)
          _t('ask.a.more', {'n': _n(lines.length - _maxLines)}),
      ],
      papers: unique.take(_maxLines).toList(),
      source: AskSource.local,
    );
  }

  /// "এই মাসে", "নভেম্বর ২০২৬", "in the next 7 days" …
  String periodLabel(AskPeriod p) => switch (p.kind) {
    AskPeriodKind.month => BanglaNumber.localizeDigits(
      DateFormat('MMMM y', lang).format(p.from),
      lang: lang,
    ),
    AskPeriodKind.year => BanglaNumber.localizeDigits(
      '${p.from.year}',
      lang: lang,
    ),
    final k => _t('ask.period.${k.name}'),
  };
}
