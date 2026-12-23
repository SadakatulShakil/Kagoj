import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../app_database.dart';
import '../enums.dart';
import '../search_text.dart';
import '../tables/ai_jobs.dart';
import '../tables/paper_fields.dart';
import '../tables/papers.dart';
import '../tables/reminders.dart';

part 'papers_dao.g.dart';

/// Papers + their fields + the FTS index (kept in sync on every write).
@DriftAccessor(
  tables: [Papers, PaperFields, Reminders, AiJobs],
  include: {'../tables/search.drift'},
)
class PapersDao extends DatabaseAccessor<AppDatabase> with _$PapersDaoMixin {
  PapersDao(super.attachedDatabase);

  static const _uuid = Uuid();

  DateTime get _now => attachedDatabase.clock();

  // ── Writes ────────────────────────────────────────────────────────────────

  /// Inserts a paper with its fields in one transaction and indexes it.
  /// `id`, `createdAt`, `updatedAt` are filled when absent. Returns the id.
  Future<String> createPaper(
    PapersCompanion paper, {
    List<PaperFieldsCompanion> fields = const [],
  }) {
    return transaction(() async {
      final now = _now;
      final id = paper.id.present ? paper.id.value : _uuid.v4();
      await into(papers).insert(
        paper.copyWith(
          id: Value(id),
          createdAt: paper.createdAt.present ? paper.createdAt : Value(now),
          updatedAt: Value(now),
        ),
      );
      await _insertFields(id, fields, now);
      await _reindex(id);
      return id;
    });
  }

  /// Applies [changes] to paper [id], bumps `updatedAt`, re-indexes.
  Future<void> updatePaper(String id, PapersCompanion changes) {
    return transaction(() async {
      await (update(papers)..where((p) => p.id.equals(id))).write(
        changes.copyWith(id: const Value.absent(), updatedAt: Value(_now)),
      );
      await _reindex(id);
    });
  }

  /// Replaces the fields of [paperId] (e.g. after an AI read).
  ///
  /// With [keepUserEdited] (default) fields the user corrected are kept and
  /// incoming fields with the same `key` are dropped — AI never overwrites
  /// a human correction.
  Future<void> replaceFields(
    String paperId,
    List<PaperFieldsCompanion> fields, {
    bool keepUserEdited = true,
  }) {
    return transaction(() async {
      final now = _now;
      final keptKeys = <String>{};
      if (keepUserEdited) {
        final kept =
            await (select(paperFields)..where(
                  (f) =>
                      f.paperId.equals(paperId) & f.isUserEdited.equals(true),
                ))
                .get();
        keptKeys.addAll(kept.map((f) => f.key));
        await (delete(paperFields)..where(
              (f) => f.paperId.equals(paperId) & f.isUserEdited.equals(false),
            ))
            .go();
      } else {
        await (delete(
          paperFields,
        )..where((f) => f.paperId.equals(paperId))).go();
      }
      final incoming = fields
          .where((f) => !keptKeys.contains(f.key.value))
          .toList();
      await _insertFields(paperId, incoming, now);
      await _touch(paperId, now);
      await _reindex(paperId);
    });
  }

  /// Writes an AI read onto [paperId] without overriding the user:
  /// - [type] only if the paper is still `other`, [title] only if empty;
  /// - [summary] always (AI-owned);
  /// - [amountPoisha] / [documentDate] only if not set yet;
  /// - [fields] via [replaceFields] (user-edited fields win).
  Future<void> applyAiRead(
    String paperId, {
    required PaperType type,
    required String title,
    required String summary,
    required List<PaperFieldsCompanion> fields,
    int? amountPoisha,
    DateTime? documentDate,
  }) {
    return transaction(() async {
      final paper = await getPaper(paperId);
      if (paper == null) return;
      await (update(papers)..where((p) => p.id.equals(paperId))).write(
        PapersCompanion(
          type: paper.type == PaperType.other
              ? Value(type)
              : const Value.absent(),
          title: paper.title.trim().isEmpty && title.trim().isNotEmpty
              ? Value(title.trim())
              : const Value.absent(),
          summary: summary.trim().isEmpty
              ? const Value.absent()
              : Value(summary.trim()),
          amountPoisha: paper.amountPoisha == null && amountPoisha != null
              ? Value(amountPoisha)
              : const Value.absent(),
          documentDate: paper.documentDate == null && documentDate != null
              ? Value(documentDate)
              : const Value.absent(),
        ),
      );
      // Touches updatedAt and re-indexes (title/summary included).
      await replaceFields(paperId, fields);
    });
  }

  /// Saves the paper screen's edit form in one transaction, re-indexing once.
  ///
  /// - [paper]: changed paper columns (absent values are left alone);
  /// - [upserts]: fields with an `id` are updated, without one are inserted
  ///   (key `user_<uuid>` when none is given). Every written field is marked
  ///   user-edited so a later AI read keeps it; untouched fields stay AI-owned;
  /// - [deleteIds]: fields to remove.
  Future<void> applyUserEdits(
    String paperId, {
    PapersCompanion paper = const PapersCompanion(),
    List<PaperFieldsCompanion> upserts = const [],
    List<String> deleteIds = const [],
  }) {
    return transaction(() async {
      final now = _now;
      await (update(papers)..where((p) => p.id.equals(paperId))).write(
        paper.copyWith(id: const Value.absent(), updatedAt: Value(now)),
      );
      if (deleteIds.isNotEmpty) {
        await (delete(
          paperFields,
        )..where((f) => f.paperId.equals(paperId) & f.id.isIn(deleteIds))).go();
      }
      for (final f in upserts) {
        if (f.id.present) {
          await (update(paperFields)..where(
                (x) => x.id.equals(f.id.value) & x.paperId.equals(paperId),
              ))
              .write(
                f.copyWith(
                  id: const Value.absent(),
                  paperId: const Value.absent(),
                  key: const Value.absent(),
                  isUserEdited: const Value(true),
                  updatedAt: Value(now),
                ),
              );
        } else {
          await into(paperFields).insert(
            f.copyWith(
              id: Value(_uuid.v4()),
              paperId: Value(paperId),
              key: f.key.present ? f.key : Value('user_${_uuid.v4()}'),
              isUserEdited: const Value(true),
              updatedAt: Value(now),
            ),
          );
        }
      }
      await _reindex(paperId);
    });
  }

  /// User edit of a single field value — marks it user-edited.
  Future<void> updateFieldValue(String fieldId, String value) {
    return transaction(() async {
      final field = await (select(
        paperFields,
      )..where((f) => f.id.equals(fieldId))).getSingle();
      final now = _now;
      await (update(paperFields)..where((f) => f.id.equals(fieldId))).write(
        PaperFieldsCompanion(
          value: Value(value),
          isUserEdited: const Value(true),
          updatedAt: Value(now),
        ),
      );
      await _touch(field.paperId, now);
      await _reindex(field.paperId);
    });
  }

  /// Adds one user-entered field (manual entry path).
  Future<String> addField(String paperId, PaperFieldsCompanion field) {
    return transaction(() async {
      final now = _now;
      final id = field.id.present ? field.id.value : _uuid.v4();
      await into(paperFields).insert(
        field.copyWith(
          id: Value(id),
          paperId: Value(paperId),
          isUserEdited: const Value(true),
          updatedAt: Value(now),
        ),
      );
      await _touch(paperId, now);
      await _reindex(paperId);
      return id;
    });
  }

  Future<void> deleteField(String fieldId) {
    return transaction(() async {
      final field = await (select(
        paperFields,
      )..where((f) => f.id.equals(fieldId))).getSingleOrNull();
      if (field == null) return;
      await (delete(paperFields)..where((f) => f.id.equals(fieldId))).go();
      await _touch(field.paperId, _now);
      await _reindex(field.paperId);
    });
  }

  Future<void> setFavorite(String id, bool value) =>
      updatePaper(id, PapersCompanion(isFavorite: Value(value)));

  /// Tombstones the paper (kept for sync), removes it from search, tombstones
  /// its reminders and drops its pending AI job.
  Future<void> softDelete(String id) {
    return transaction(() async {
      final now = _now;
      await (update(papers)..where((p) => p.id.equals(id))).write(
        PapersCompanion(isDeleted: const Value(true), updatedAt: Value(now)),
      );
      await (update(reminders)..where((r) => r.paperId.equals(id))).write(
        RemindersCompanion(isDeleted: const Value(true), updatedAt: Value(now)),
      );
      await (delete(aiJobs)..where((j) => j.paperId.equals(id))).go();
      await (delete(papersFts)..where((f) => f.paperId.equals(id))).go();
    });
  }

  // ── Reads ─────────────────────────────────────────────────────────────────

  SimpleSelectStatement<$PapersTable, Paper> _visible({
    PaperType? type,
    bool favoritesOnly = false,
  }) {
    final q = select(papers)..where((p) => p.isDeleted.equals(false));
    if (type != null) q.where((p) => p.type.equalsValue(type));
    if (favoritesOnly) q.where((p) => p.isFavorite.equals(true));
    return q..orderBy([
      (p) => OrderingTerm.desc(p.createdAt),
      (p) => OrderingTerm.asc(p.id),
    ]);
  }

  /// Vault list, newest first; optionally filtered by [type] / favourites.
  Stream<List<Paper>> watchPapers({
    PaperType? type,
    bool favoritesOnly = false,
  }) => _visible(type: type, favoritesOnly: favoritesOnly).watch();

  Future<List<Paper>> getPapers({PaperType? type}) =>
      _visible(type: type).get();

  Future<Paper?> getPaper(String id) =>
      (select(papers)..where((p) => p.id.equals(id))).getSingleOrNull();

  Stream<Paper?> watchPaper(String id) =>
      (select(papers)..where((p) => p.id.equals(id))).watchSingleOrNull();

  SimpleSelectStatement<$PaperFieldsTable, PaperField> _fieldsOf(
    String paperId,
  ) => select(paperFields)
    ..where((f) => f.paperId.equals(paperId))
    ..orderBy([
      (f) => OrderingTerm.asc(f.sortOrder),
      (f) => OrderingTerm.asc(f.label),
    ]);

  Future<List<PaperField>> getFields(String paperId) =>
      _fieldsOf(paperId).get();

  Stream<List<PaperField>> watchFields(String paperId) =>
      _fieldsOf(paperId).watch();

  /// Visible paper counts per type (filter chips).
  Stream<Map<PaperType, int>> watchCountsByType() {
    final count = papers.id.count();
    final q = selectOnly(papers)
      ..addColumns([papers.type, count])
      ..where(papers.isDeleted.equals(false))
      ..groupBy([papers.type]);
    return q.watch().map(
      (rows) => {
        for (final r in rows)
          PaperType.parse(r.read(papers.type)): r.read(count) ?? 0,
      },
    );
  }

  /// Full-text search (Bangla + English, prefix matching), best match first.
  Future<List<Paper>> search(
    String query, {
    PaperType? type,
    bool favoritesOnly = false,
    int limit = 50,
  }) async {
    final match = SearchText.toMatchQuery(query);
    if (match == null) return const [];
    return _searchQuery(
      match,
      type: type,
      favoritesOnly: favoritesOnly,
      limit: limit,
    ).get();
  }

  /// [search] as a stream: re-runs whenever papers or the index change
  /// (e.g. an AI read lands while results are on screen).
  Stream<List<Paper>> watchSearch(
    String query, {
    PaperType? type,
    bool favoritesOnly = false,
    int limit = 50,
  }) {
    final match = SearchText.toMatchQuery(query);
    if (match == null) return Stream.value(const []);
    return _searchQuery(
      match,
      type: type,
      favoritesOnly: favoritesOnly,
      limit: limit,
    ).watch();
  }

  /// Papers matching ANY of [terms] (prefix, OR), best match first — for
  /// Ask, where a question's words rarely all appear on one paper.
  Future<List<Paper>> searchAny(
    Iterable<String> terms, {
    PaperType? type,
    int limit = 20,
  }) async {
    final parts = [
      for (final t in terms)
        if (SearchText.toMatchQuery(t) case final m?) '($m)',
    ];
    if (parts.isEmpty) return const [];
    return _searchQuery(
      parts.join(' OR '),
      type: type,
      favoritesOnly: false,
      limit: limit,
    ).get();
  }

  /// Fields of several papers at once, by paper id (sorted like [getFields]).
  Future<Map<String, List<PaperField>>> fieldsFor(
    Iterable<String> paperIds,
  ) async {
    final ids = paperIds.toSet();
    if (ids.isEmpty) return const {};
    final rows =
        await (select(paperFields)
              ..where((f) => f.paperId.isIn(ids))
              ..orderBy([
                (f) => OrderingTerm.asc(f.sortOrder),
                (f) => OrderingTerm.asc(f.label),
              ]))
            .get();
    final out = <String, List<PaperField>>{};
    for (final f in rows) {
      (out[f.paperId] ??= []).add(f);
    }
    return out;
  }

  Selectable<Paper> _searchQuery(
    String match, {
    PaperType? type,
    required bool favoritesOnly,
    required int limit,
  }) {
    final typeFilter = type == null ? '' : 'AND p.type = ? ';
    final favFilter = favoritesOnly ? 'AND p.is_favorite = 1 ' : '';
    return customSelect(
      'SELECT p.* FROM papers_fts '
      'INNER JOIN papers p ON p.id = papers_fts.paper_id '
      'WHERE papers_fts MATCH ? AND p.is_deleted = 0 $typeFilter$favFilter'
      'ORDER BY bm25(papers_fts), p.created_at DESC '
      'LIMIT ?',
      variables: [
        Variable.withString(match),
        if (type != null) Variable.withString(type.name),
        Variable.withInt(limit),
      ],
      readsFrom: {papers, papersFts},
    ).asyncMap(papers.mapFromRow);
  }

  // ── Internals ─────────────────────────────────────────────────────────────

  Future<void> _insertFields(
    String paperId,
    List<PaperFieldsCompanion> fields,
    DateTime now,
  ) async {
    if (fields.isEmpty) return;
    await batch((b) {
      b.insertAll(paperFields, [
        for (var i = 0; i < fields.length; i++)
          fields[i].copyWith(
            id: fields[i].id.present ? fields[i].id : Value(_uuid.v4()),
            paperId: Value(paperId),
            sortOrder: fields[i].sortOrder.present
                ? fields[i].sortOrder
                : Value(i),
            updatedAt: Value(now),
          ),
      ]);
    });
  }

  Future<void> _touch(String paperId, DateTime now) =>
      (update(papers)..where((p) => p.id.equals(paperId))).write(
        PapersCompanion(updatedAt: Value(now)),
      );

  /// Rebuilds the FTS row for [paperId] from the current paper + fields.
  Future<void> _reindex(String paperId) async {
    await (delete(papersFts)..where((f) => f.paperId.equals(paperId))).go();
    final paper = await getPaper(paperId);
    if (paper == null || paper.isDeleted) return;
    final fields = await getFields(paperId);
    String n(String? s) => SearchText.normalize(s ?? '');
    await into(papersFts).insert(
      PapersFtsCompanion.insert(
        paperId: paperId,
        title: n(paper.title),
        issuer: n(paper.issuer),
        summary: n(paper.summary),
        ocrText: n(paper.ocrText),
        fields: n(fields.map((f) => '${f.label} ${f.value}').join('\n')),
      ),
    );
  }
}
