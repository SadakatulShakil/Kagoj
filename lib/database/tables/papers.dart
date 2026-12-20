import 'package:drift/drift.dart';

import '../enums.dart';

/// One captured paper. Synced to Drive (phase 11): UUID id, `updatedAt` for
/// per-record merge, `isDeleted` tombstones instead of hard deletes.
@DataClassName('Paper')
@TableIndex(name: 'idx_papers_list', columns: {#isDeleted, #createdAt})
@TableIndex(name: 'idx_papers_type', columns: {#type, #isDeleted})
class Papers extends Table {
  TextColumn get id => text()();
  TextColumn get type =>
      textEnum<PaperType>().withDefault(Constant(PaperType.other.name))();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get issuer => text().nullable()();
  DateTimeColumn get documentDate => dateTime().nullable()();

  /// Money in poisha (1 ৳ = 100 poisha) — never floating point.
  IntColumn get amountPoisha => integer().nullable()();
  TextColumn get currency => text().withDefault(const Constant('BDT'))();

  /// Local image/PDF path (app documents dir, relative to it).
  TextColumn get filePath => text()();
  TextColumn get thumbPath => text().nullable()();
  TextColumn get mimeType => text().withDefault(const Constant('image/jpeg'))();
  IntColumn get pageCount => integer().withDefault(const Constant(1))();

  TextColumn get summary => text().nullable()();
  TextColumn get ocrText => text().nullable()();
  TextColumn get aiStatus =>
      textEnum<AiStatus>().withDefault(Constant(AiStatus.none.name))();

  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get syncedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
