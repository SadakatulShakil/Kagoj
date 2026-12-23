import 'package:flutter/foundation.dart';

import '../../database/enums.dart';
import '../error/result.dart';

/// AI reading of papers. The only implementation today is
/// `WorkerAiProvider` (our Cloudflare Worker); the model behind it is chosen
/// server-side, so the app never changes when the provider does.
///
/// Errors come back as `Failure` with an `AppException`:
/// `OfflineException`, `NetworkException`, `AuthException`,
/// `AiDisabledException`, `QuotaExceededException` (user or service — keep
/// the paper as "AI reading waiting"), `AiSafetyBlockedException`,
/// `InvalidAiResponseException`, `ValidationException`.
abstract interface class AiClient {
  Future<Result<AiReadResult>> readPaper(AiReadRequest request);

  /// A question about the user's papers (phase 9, text only). Same errors;
  /// `QuotaExceededException(isUserQuota)` = this month's AI questions used.
  Future<Result<AiAskResult>> askPapers(AiAskRequest request);
}

@immutable
class AiImage {
  const AiImage({required this.bytes, this.mimeType = 'image/jpeg'});
  final Uint8List bytes;
  final String mimeType;
}

@immutable
class AiReadRequest {
  const AiReadRequest({
    required this.paperId,
    required this.images,
    required this.locale,
  });

  final String paperId;

  /// Already downscaled (see `AiImagePreparer`).
  final List<AiImage> images;

  /// `bn` or `en`.
  final String locale;
}

@immutable
class AiField {
  const AiField({
    required this.key,
    required this.label,
    required this.value,
    required this.valueType,
    required this.confidence,
  });

  final String key;
  final String label;
  final String value;
  final FieldValueType valueType;
  final double confidence;
}

@immutable
class AiReminder {
  const AiReminder({
    required this.title,
    required this.date,
    required this.repeat,
  });

  final String title;

  /// Local date (no time part).
  final DateTime date;
  final ReminderRepeat repeat;
}

@immutable
class AiQuota {
  const AiQuota({
    required this.month,
    required this.used,
    required this.limit,
    required this.premium,
  });

  /// `yyyy-MM` (Asia/Dhaka).
  final String month;
  final int used;
  final int limit;
  final bool premium;
}

@immutable
class AiReadResult {
  const AiReadResult({
    required this.paperType,
    required this.title,
    required this.summary,
    required this.language,
    required this.fields,
    required this.reminders,
    required this.model,
    required this.provider,
    required this.promptVersion,
    this.quota,
  });

  final PaperType paperType;
  final String title;
  final String summary;

  /// `bn`, `en` or `mixed`.
  final String language;
  final List<AiField> fields;
  final List<AiReminder> reminders;

  /// Stored in `ai_jobs.model_used`.
  final String model;
  final String provider;
  final String promptVersion;
  final AiQuota? quota;

  /// Parses the Worker's `/v1/read` 200 body. Throws [FormatException] on a
  /// broken structure (mapped to `InvalidAiResponseException`). Bad items
  /// are skipped — the Worker already validated, this is defence in depth.
  factory AiReadResult.fromJson(Map<String, dynamic> json) {
    final r = json['result'];
    if (r is! Map<String, dynamic>) {
      throw const FormatException('missing result');
    }
    final fields = <AiField>[];
    for (final f in _list(r['fields'])) {
      if (f is! Map) continue;
      final key = f['key'], value = f['value'];
      if (key is! String || value is! String || value.isEmpty) continue;
      fields.add(
        AiField(
          key: key,
          label: f['label'] is String ? f['label'] as String : key,
          value: value,
          valueType: _byName(
            FieldValueType.values,
            f['value_type'],
            FieldValueType.text,
          ),
          confidence: (f['confidence'] is num)
              ? (f['confidence'] as num).toDouble().clamp(0, 1).toDouble()
              : 0.5,
        ),
      );
    }
    final reminders = <AiReminder>[];
    for (final m in _list(r['reminders'])) {
      if (m is! Map) continue;
      final date = m['date'] is String
          ? DateTime.tryParse(m['date'] as String)
          : null;
      if (date == null || m['title'] is! String) continue;
      reminders.add(
        AiReminder(
          title: m['title'] as String,
          date: DateTime(date.year, date.month, date.day),
          repeat: _byName(
            ReminderRepeat.values,
            m['repeat'],
            ReminderRepeat.none,
          ),
        ),
      );
    }
    final q = json['quota'];
    return AiReadResult(
      paperType: PaperType.parse(r['paper_type'] as String?),
      title: (r['title'] as String?) ?? '',
      summary: (r['summary'] as String?) ?? '',
      language: (r['language'] as String?) ?? 'mixed',
      fields: List.unmodifiable(fields),
      reminders: List.unmodifiable(reminders),
      model: (json['model'] as String?) ?? 'unknown',
      provider: (json['provider'] as String?) ?? 'unknown',
      promptVersion: (json['promptVersion'] as String?) ?? '',
      quota: q is Map
          ? AiQuota(
              month: '${q['month'] ?? ''}',
              used: (q['used'] as num?)?.toInt() ?? 0,
              limit: (q['limit'] as num?)?.toInt() ?? 0,
              premium: q['premium'] == true,
            )
          : null,
    );
  }

  static List<Object?> _list(Object? v) {
    if (v == null) return const [];
    if (v is! List) throw const FormatException('expected a list');
    return v;
  }

  static T _byName<T extends Enum>(List<T> values, Object? name, T fallback) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }
}

// ── Ask (phase 9) ─────────────────────────────────────────────────────────

@immutable
class AiAskField {
  const AiAskField({
    required this.label,
    required this.value,
    required this.valueType,
  });

  final String label;

  /// ID-like values arrive here already masked (`••••4521`).
  final String value;
  final FieldValueType valueType;

  Map<String, Object?> toJson() => {
    'label': label,
    'value': value,
    'valueType': valueType.name,
  };
}

/// One paper as the AI sees it: no image, no file, no OCR text.
@immutable
class AiAskPaper {
  const AiAskPaper({
    required this.id,
    required this.type,
    required this.title,
    this.date,
    this.fields = const [],
  });

  final String id;
  final PaperType type;
  final String title;

  /// `yyyy-MM-dd`.
  final String? date;
  final List<AiAskField> fields;

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type.name,
    'title': title,
    'date': ?date,
    'fields': [for (final f in fields) f.toJson()],
  };
}

@immutable
class AiAskRequest {
  const AiAskRequest({
    required this.requestId,
    required this.question,
    required this.locale,
    required this.papers,
  });

  /// Same id on a retry, so the Worker counts the question once.
  final String requestId;
  final String question;
  final String locale;
  final List<AiAskPaper> papers;
}

@immutable
class AiAskResult {
  const AiAskResult({
    required this.answer,
    required this.found,
    required this.paperIds,
    this.quota,
  });

  final String answer;

  /// False: the papers sent did not contain the answer.
  final bool found;

  /// Papers the answer used (only ids that were sent).
  final List<String> paperIds;
  final AiQuota? quota;

  /// Parses the Worker's `/v1/ask` 200 body; [FormatException] if broken.
  factory AiAskResult.fromJson(Map<String, dynamic> json) {
    final r = json['result'];
    if (r is! Map || r['answer'] is! String) {
      throw const FormatException('missing result.answer');
    }
    final ids = r['paper_ids'];
    final q = json['quota'];
    return AiAskResult(
      answer: (r['answer'] as String).trim(),
      found: r['found'] != false,
      paperIds: [
        if (ids is List)
          for (final id in ids)
            if (id is String) id,
      ],
      quota: q is Map
          ? AiQuota(
              month: '${q['month'] ?? ''}',
              used: (q['used'] as num?)?.toInt() ?? 0,
              limit: (q['limit'] as num?)?.toInt() ?? 0,
              premium: q['premium'] == true,
            )
          : null,
    );
  }
}
