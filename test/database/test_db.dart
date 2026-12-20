import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';

/// Controllable clock for deterministic timestamps/backoff/quota months.
class TestClock {
  TestClock(this.now);
  DateTime now;
  DateTime call() => now;
  void advance(Duration d) => now = now.add(d);
}

/// In-memory (unencrypted) database on the host's sqlite3 (FTS5 included).
AppDatabase openTestDb(TestClock clock) {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(NativeDatabase.memory(), clock: clock.call);
}

/// A paper as capture would create it (id + timestamps filled by the DAO).
PapersCompanion samplePaper({
  String title = 'Sample',
  PaperType type = PaperType.other,
  String? issuer,
  String? summary,
  String? ocrText,
}) => PapersCompanion(
  title: Value(title),
  type: Value(type),
  issuer: Value(issuer),
  summary: Value(summary),
  ocrText: Value(ocrText),
  filePath: Value('papers/${title.hashCode}.jpg'),
);

PaperFieldsCompanion sampleField(String key, String label, String value) =>
    PaperFieldsCompanion(
      key: Value(key),
      label: Value(label),
      value: Value(value),
    );
