import 'package:drift/drift.dart';

import '../enums.dart';
import 'papers.dart';

/// Structured key/value pairs extracted by AI or typed by the user
/// (e.g. `due_date`, `account_no`, `seat`). Fields marked [isUserEdited]
/// survive an AI re-read.
@DataClassName('PaperField')
@TableIndex(name: 'idx_fields_paper', columns: {#paperId, #sortOrder})
class PaperFields extends Table {
  TextColumn get id => text()();
  TextColumn get paperId =>
      text().references(Papers, #id, onDelete: KeyAction.cascade)();

  /// Stable machine key (snake_case English), used for logic and merges.
  TextColumn get key => text()();

  /// Display label as extracted (may be Bangla).
  TextColumn get label => text()();
  TextColumn get value => text()();
  TextColumn get valueType => textEnum<FieldValueType>().withDefault(
    Constant(FieldValueType.text.name),
  )();

  /// 0..1 model confidence; null for user-entered.
  RealColumn get confidence => real().nullable()();
  BoolColumn get isUserEdited => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
