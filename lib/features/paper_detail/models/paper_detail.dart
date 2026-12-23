import '../../../database/app_database.dart';

/// A paper with its extracted / typed fields, as the paper screen shows it.
class PaperDetail {
  const PaperDetail({required this.paper, required this.fields});

  final Paper paper;
  final List<PaperField> fields;
}
