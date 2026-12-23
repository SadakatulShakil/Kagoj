import '../../../database/enums.dart';
import '../../../database/search_text.dart';
import '../models/ask_query.dart';

/// Turns a Bangla or English question into an [AskQuery] with keyword rules:
/// no network, no model. Words are matched after [SearchText.normalize]
/// (Bangla digits → ASCII, lower case) and with nukta letters unified
/// (য়/য়, ড়/ড়, ঢ়/ঢ়), so keyboard differences don't matter. Bangla keywords of
/// 3+ code units also match inflected forms by prefix ("বিলের", "মাসে").
class AskQueryParser {
  AskQueryParser({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  static final _separator = RegExp(r'[^\p{L}\p{N}\p{M}]+', unicode: true);

  AskQuery parse(String text) {
    final now = _clock();
    final words = SearchText.normalize(
      text,
    ).split(_separator).where((w) => w.isNotEmpty).toList();
    final keys = [for (final w in words) _key(w)];
    final used = <int>{};

    final period = _period(keys, used, now);
    final type = _type(keys, used);
    final hint = _numberHint(keys, used, type);

    bool has(Set<String> set) {
      var found = false;
      for (var i = 0; i < keys.length; i++) {
        if (_inSet(keys[i], set)) {
          used.add(i);
          found = true;
        }
      }
      return found;
    }

    final total = has(_totalWords);
    final upcoming = has(_upcomingWords);
    final due = has(_dueWords) || _pairAt(keys, 'last', 'date', used);
    final amount =
        has(_amountWords) ||
        _pairAt(keys, 'how', 'much', used) ||
        _pairAt(keys, 'দাম', 'কত', used);
    final pay = has(_payWords);

    final terms = _terms(words, keys, used);
    final soon =
        period?.kind == AskPeriodKind.today ||
        period?.kind == AskPeriodKind.thisWeek;

    final AskIntent intent;
    if (total) {
      intent = AskIntent.total;
    } else if (upcoming || soon) {
      intent = AskIntent.upcoming;
    } else if (hint != null) {
      intent = AskIntent.number;
    } else if (due) {
      // "এই মাসে কী কী দিতে হবে?" lists; "ডেসকো বিল কবে?" looks one up.
      intent = period?.kind == AskPeriodKind.thisMonth && terms.isEmpty
          ? AskIntent.upcoming
          : AskIntent.due;
    } else if (amount) {
      intent = period != null ? AskIntent.total : AskIntent.amount;
    } else if (pay && period != null) {
      intent = AskIntent.upcoming;
    } else if (pay) {
      intent = AskIntent.due;
    } else {
      intent = AskIntent.find;
    }

    return AskQuery(
      text: text.trim(),
      intent: intent,
      type: type,
      terms: terms,
      period: period,
      numberHint: hint,
    );
  }

  // ── Period ────────────────────────────────────────────────────────────

  AskPeriod? _period(List<String> k, Set<int> used, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    int? year;
    for (var i = 0; i < k.length; i++) {
      final y = int.tryParse(k[i]);
      if (y != null && k[i].length == 4 && y >= 2000 && y <= 2099) {
        year = y;
        used.add(i);
      }
    }

    int? month;
    for (var i = 0; i < k.length && month == null; i++) {
      final w = k[i];
      for (final (m, names) in _monthNames.indexed) {
        if (_inSet(w, names)) {
          month = m + 1;
          used.add(i);
          break;
        }
      }
      // English "may" only as a month: "in may", "may 2025", "last may".
      if (month == null && w == 'may') {
        final prev = i > 0 ? k[i - 1] : '';
        if (year != null || const {'in', 'of', 'last', 'this'}.contains(prev)) {
          month = 5;
          used.add(i);
        }
      }
    }
    if (month != null) {
      // No year: the latest such month that has started.
      final y =
          year ??
          (DateTime(now.year, month).isAfter(now) ? now.year - 1 : now.year);
      return AskPeriod(
        from: DateTime(y, month),
        to: DateTime(y, month + 1),
        kind: AskPeriodKind.month,
      );
    }

    // "<this/last> <unit>" in either language.
    for (var i = 0; i < k.length; i++) {
      final unit = _unitOf(k[i]);
      if (unit == null) continue;
      final prev = i > 0 ? k[i - 1] : '';
      final last = _inSet(prev, _lastWords);
      final thisOrNext =
          _inSet(prev, _thisWords) ||
          // "৭ দিন" / "7 days".
          (unit == 'day' && prev == '7');
      if (!last && !thisOrNext) continue;
      used
        ..add(i)
        ..add(i - 1);
      switch ((unit, last)) {
        case ('week', _) || ('day', _):
          return AskPeriod(
            from: today,
            to: today.add(const Duration(days: 8)),
            kind: AskPeriodKind.thisWeek,
          );
        case ('month', false):
          return AskPeriod(
            from: DateTime(now.year, now.month),
            to: DateTime(now.year, now.month + 1),
            kind: AskPeriodKind.thisMonth,
          );
        case ('month', true):
          return AskPeriod(
            from: DateTime(now.year, now.month - 1),
            to: DateTime(now.year, now.month),
            kind: AskPeriodKind.lastMonth,
          );
        case ('year', false):
          return AskPeriod(
            from: DateTime(now.year),
            to: DateTime(now.year + 1),
            kind: AskPeriodKind.thisYear,
          );
        case ('year', true):
          return AskPeriod(
            from: DateTime(now.year - 1),
            to: DateTime(now.year),
            kind: AskPeriodKind.lastYear,
          );
      }
    }

    for (var i = 0; i < k.length; i++) {
      if (_inSet(k[i], _todayWords)) {
        used.add(i);
        return AskPeriod(
          from: today,
          to: today.add(const Duration(days: 1)),
          kind: AskPeriodKind.today,
        );
      }
    }

    if (year != null) {
      return AskPeriod(
        from: DateTime(year),
        to: DateTime(year + 1),
        kind: AskPeriodKind.year,
      );
    }
    return null;
  }

  static String? _unitOf(String w) {
    if (_inSet(w, const {'সপ্তাহ', 'week', 'weeks'})) return 'week';
    if (_inSet(w, const {'মাস', 'month', 'months'})) return 'month';
    if (_inSet(w, const {'বছর', 'বৎসর', 'year', 'years'})) return 'year';
    if (w == 'দিন' || w == 'দিনে' || w == 'days') return 'day';
    return null;
  }

  // ── Type, number hint ────────────────────────────────────────────────

  PaperType? _type(List<String> k, Set<int> used) {
    // Two-word names first.
    for (var i = 0; i + 1 < k.length; i++) {
      final pair = (k[i], k[i + 1]);
      final type = switch (pair) {
        ('national', 'id') || ('id', 'card') => PaperType.nid,
        _
            when _inSet(pair.$1, const {'জাতীয়'}) &&
                _inSet(pair.$2, const {'পরিচয়'}) =>
          PaperType.nid,
        _ => null,
      };
      if (type != null) {
        used.addAll([i, i + 1]);
        return type;
      }
    }
    for (var i = 0; i < k.length; i++) {
      for (final MapEntry(key: type, value: words) in _typeWords.entries) {
        if (_inSet(k[i], words)) {
          used.add(i);
          return type;
        }
      }
    }
    return null;
  }

  String? _numberHint(List<String> k, Set<int> used, PaperType? type) {
    String? hint;
    var generic = false;
    for (var i = 0; i < k.length; i++) {
      for (final MapEntry(key: name, value: words) in _numberWords.entries) {
        if (_inSet(k[i], words)) {
          used.add(i);
          if (name == 'number') {
            generic = true;
          } else {
            hint ??= name;
          }
        }
      }
    }
    if (hint != null) return hint;
    if (generic) return type == PaperType.nid ? 'nid' : 'number';
    return null;
  }

  // ── Terms ─────────────────────────────────────────────────────────────

  List<String> _terms(List<String> words, List<String> keys, Set<int> used) {
    final out = <String>{};
    for (var i = 0; i < words.length; i++) {
      if (used.contains(i)) continue;
      final k = keys[i];
      if (_stop.contains(k) || (k.length < 2 && int.tryParse(k) == null)) {
        continue;
      }
      var expanded = false;
      for (final MapEntry(key: triggers, value: extra) in _synonyms.entries) {
        if (_inSet(k, triggers)) {
          out.addAll(extra);
          expanded = true;
        }
      }
      if (expanded) continue;
      out.add(words[i]);
      final stem = _stem(words[i]);
      if (stem != words[i]) out.add(stem);
    }
    return out.toList();
  }

  static const _bnSuffixes = [
    // য় appears precomposed (U+09DF) or as য + nukta, depending on keyboard.
    'গুলোর',
    'গুলো',
    'গুলি',
    'দের',
    'য\u09BCের',
    '\u09DFের',
    'ের',
    'এর',
    'টির',
    'টার',
    'টি',
    'টা',
    'তে',
    'কে',
    'র',
    'য\u09BC',
    '\u09DF', //
  ];

  /// Drops one common Bangla case/classifier ending: "স্যামসাংয়ের" →
  /// "স্যামসাং". The FTS search is by prefix, so a short stem is enough.
  static String _stem(String w) {
    for (final s in _bnSuffixes) {
      if (w.length - s.length >= 2 && w.endsWith(s)) {
        return w.substring(0, w.length - s.length);
      }
    }
    return w;
  }

  // ── Matching helpers ─────────────────────────────────────────────────

  static const _nukta = {
    '\u09DF': '\u09AF\u09BC', // য়
    '\u09DC': '\u09A1\u09BC', // ড়
    '\u09DD': '\u09A2\u09BC', // ঢ়
  };

  static String _key(String w) {
    var out = w;
    _nukta.forEach((a, b) => out = out.replaceAll(a, b));
    return out;
  }

  /// Keyed by the (const, canonical) word-list sets above.
  static final _cache = Map<Set<String>, Set<String>>.identity();

  /// [w] is one of [set], or (Bangla keywords of 3+ units) starts with one.
  static bool _inSet(String w, Set<String> set) {
    final keys = _cache.putIfAbsent(set, () => {for (final s in set) _key(s)});
    if (keys.contains(w)) return true;
    for (final s in keys) {
      if (s.length >= 3 && _isBangla(s) && w.startsWith(s)) return true;
    }
    return false;
  }

  static bool _isBangla(String s) {
    final c = s.codeUnitAt(0);
    return c >= 0x0980 && c <= 0x09FF;
  }

  static bool _pairAt(List<String> k, String a, String b, Set<int> used) {
    final ka = _key(a), kb = _key(b);
    for (var i = 0; i + 1 < k.length; i++) {
      if (k[i] == ka && k[i + 1] == kb) {
        used.addAll([i, i + 1]);
        return true;
      }
    }
    return false;
  }

  // ── Word lists ───────────────────────────────────────────────────────

  static const _thisWords = {
    'এই', 'চলতি', 'আগামী', 'সামনের', 'পরের', 'this', 'next', 'coming', //
  };
  static const _lastWords = {'গত', 'আগের', 'বিগত', 'last', 'previous', 'past'};
  static const _todayWords = {'আজ', 'আজকে', 'আজকের', 'today'};

  static const _monthNames = [
    {'জানুয়ারি', 'জানুয়ারী', 'january', 'jan'},
    {'ফেব্রুয়ারি', 'ফেব্রুয়ারী', 'february', 'feb'},
    {'মার্চ', 'march', 'mar'},
    {'এপ্রিল', 'april', 'apr'},
    {'মে', 'মে-তে'},
    {'জুন', 'june', 'jun'},
    {'জুলাই', 'july', 'jul'},
    {'আগস্ট', 'আগষ্ট', 'august', 'aug'},
    {'সেপ্টেম্বর', 'september', 'sep', 'sept'},
    {'অক্টোবর', 'october', 'oct'},
    {'নভেম্বর', 'november', 'nov'},
    {'ডিসেম্বর', 'december', 'dec'},
  ];

  static const _typeWords = {
    PaperType.bill: {'বিল', 'bill', 'bills'},
    PaperType.ticket: {'টিকিট', 'টিকেট', 'ticket', 'tickets'},
    PaperType.nid: {'এনআইডি', 'পরিচয়পত্র', 'nid'},
    PaperType.warranty: {
      'ওয়ারেন্টি', 'ওয়ারেন্টী', 'গ্যারান্টি', //
      'warranty', 'guarantee',
    },
    PaperType.receipt: {
      'রসিদ', 'রশিদ', 'মেমো', 'ইনভয়েস', //
      'receipt', 'receipts', 'memo', 'invoice',
    },
    PaperType.schoolNotice: {'নোটিশ', 'বিজ্ঞপ্তি', 'notice', 'circular'},
    PaperType.deed: {
      'দলিল', 'খতিয়ান', 'পর্চা', 'নামজারি', //
      'deed', 'deeds', 'khatian', 'porcha', 'mutation',
    },
    PaperType.prescription: {
      'প্রেসক্রিপশন', 'ব্যবস্থাপত্র', 'prescription', 'prescriptions', //
    },
  };

  static const _numberWords = {
    'account': {'অ্যাকাউন্ট', 'একাউন্ট', 'হিসাব', 'account', 'acc'},
    'meter': {'মিটার', 'meter'},
    'customer': {'গ্রাহক', 'কাস্টমার', 'customer', 'consumer'},
    'seat': {'সিট', 'আসন', 'seat'},
    'pnr': {'পিএনআর', 'pnr'},
    'phone': {'ফোন', 'মোবাইল', 'phone', 'mobile'},
    'roll': {'রোল', 'roll'},
    'dag': {'দাগ', 'dag'},
    'passport': {'পাসপোর্ট', 'passport'},
    'number': {'নম্বর', 'নাম্বার', 'number', 'আইডি', 'id'},
  };

  static const _totalWords = {
    'মোট', 'সর্বমোট', 'খরচ', 'মিলিয়ে', //
    'total', 'sum', 'spent', 'spend', 'spending', 'altogether',
  };
  static const _upcomingWords = {
    'আসন্ন', 'বাকি', 'রিমাইন্ডার', //
    'upcoming', 'pending', 'reminder', 'reminders', 'outstanding',
  };
  static const _dueWords = {
    'কবে', 'কখন', 'মেয়াদ', 'তারিখ', //
    'when', 'due', 'expire', 'expires', 'expiry', 'expiring', 'deadline',
    'date', 'valid', 'until',
  };
  static const _amountWords = {
    'কত', 'কতো', 'টাকা', 'দাম', //
    'amount', 'cost', 'costs', 'price',
  };
  static const _payWords = {
    'দিতে', 'পরিশোধ', 'জমা', 'pay', 'paying', 'payment', //
  };

  /// Question filler that never names a paper.
  static final _stop = {
    for (final w in const [
      // Bangla
      'আমার', 'আমি', 'আমাদের', 'আমাকে', 'কি', 'কী', 'কোন', 'কোনো',
      'কোথায়', 'কেমন', 'হবে', 'হয়', 'হয়েছে', 'আছে', 'ছিল', 'এর',
      'ও', 'আর', 'এবং', 'কাগজ', 'কাগজের', 'কাগজগুলো', 'করে', 'করতে',
      'দেখাও', 'দেখান', 'খুঁজে', 'খুঁজুন', 'দাও', 'দিন', 'বলো', 'বলুন',
      'দিয়েছি', 'দিলাম', 'দেব', 'শেষ', 'হচ্ছে', 'যাবে', 'লাগবে', 'সব',
      'সবগুলো', 'টা', 'টি', 'না', 'নাকি', 'কয়টা', 'কয়টি', 'সাথে',
      // English
      'my', 'i', 'me', 'the', 'a', 'an', 'is', 'are', 'was', 'were',
      'what', 'whats', 's', 'how', 'much', 'many', 'do', 'did', 'does',
      'have', 'has', 'had', 'to', 'of', 'for', 'on', 'in', 'at', 'by',
      'show', 'find', 'list', 'all', 'and', 'or', 'it', 'be', 'which',
      'where', 'any', 'please', 'tell', 'papers', 'paper', 'document',
      'documents', 'left', 'paid', 'get', 'need', 'with', 'from', 'about',
      'number', 'no', 'last', 'date',
    ])
      _key(w),
  };

  /// A generic word → the names it appears under on papers (providers).
  static const _synonyms = {
    {'বিদ্যুৎ', 'বিদ্যুত', 'electricity', 'electric'}: [
      'বিদ্যুৎ',
      'বিদ্যুত',
      'electricity',
      'ডেসকো',
      'desco',
      'ডিপিডিসি',
      'dpdc',
      'নেসকো',
      'nesco',
      'পল্লী',
      'বিউবো',
      'bpdb',
    ],
    {'গ্যাস', 'gas'}: [
      'গ্যাস',
      'gas',
      'তিতাস',
      'titas',
      'বাখরাবাদ',
      'জালালাবাদ',
    ],
    {'পানি', 'water'}: ['পানি', 'water', 'ওয়াসা', 'wasa'],
    {'ইন্টারনেট', 'internet', 'wifi', 'broadband'}: [
      'ইন্টারনেট',
      'internet',
      'wifi',
      'broadband',
    ],
    {'ট্রেন', 'রেল', 'train', 'railway'}: ['ট্রেন', 'রেল', 'train', 'railway'],
    {'বিমান', 'ফ্লাইট', 'flight', 'plane', 'air'}: [
      'বিমান',
      'ফ্লাইট',
      'flight',
      'air',
      'airlines',
    ],
    {'ফ্রিজ', 'fridge', 'refrigerator'}: ['ফ্রিজ', 'fridge', 'refrigerator'],
    // Provider names are printed in either script.
    {'ডেসকো', 'desco'}: ['ডেসকো', 'desco'],
    {'ডিপিডিসি', 'dpdc'}: ['ডিপিডিসি', 'dpdc'],
    {'নেসকো', 'nesco'}: ['নেসকো', 'nesco'],
    {'তিতাস', 'titas'}: ['তিতাস', 'titas'],
    {'ওয়াসা', 'wasa'}: ['ওয়াসা', 'wasa'],
    {'বিআরটিএ', 'brta'}: ['বিআরটিএ', 'brta'],
  };
}
