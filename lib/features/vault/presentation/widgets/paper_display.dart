import 'package:get/get.dart';

import '../../../../core/utils/bangla_number.dart';
import '../../../../database/app_database.dart';
import '../../../../database/enums.dart';

/// Display helpers shared by the vault and the paper screen.
extension PaperDisplayX on Paper {
  /// Title, else the type's name, else "Untitled paper".
  String get displayTitle {
    if (title.trim().isNotEmpty) return title;
    if (type != PaperType.other) return type.labelKey.tr;
    return 'vault.untitled'.tr;
  }

  bool get isPdf => mimeType == 'application/pdf';

  /// "৩ পাতা" / "3 pages".
  String get pagesLabel => 'vault.pages'.trParams({
    'count': BanglaNumber.localizeDigits('$pageCount'),
  });
}
