import '../../../database/enums.dart';

/// How the vault shows papers. Persisted by name — never rename a value.
enum VaultLayout {
  grid,
  list;

  static VaultLayout parse(String? value) => VaultLayout.values.firstWhere(
    (l) => l.name == value,
    orElse: () => VaultLayout.grid,
  );
}

/// Chip filters on the vault. `type == null` means all types.
class VaultFilter {
  const VaultFilter({this.type, this.favoritesOnly = false});

  final PaperType? type;
  final bool favoritesOnly;

  bool get isActive => type != null || favoritesOnly;

  /// Tapping the selected type again clears it.
  VaultFilter toggleType(PaperType value) => VaultFilter(
    type: type == value ? null : value,
    favoritesOnly: favoritesOnly,
  );

  VaultFilter toggleFavorites() =>
      VaultFilter(type: type, favoritesOnly: !favoritesOnly);

  @override
  bool operator ==(Object other) =>
      other is VaultFilter &&
      other.type == type &&
      other.favoritesOnly == favoritesOnly;

  @override
  int get hashCode => Object.hash(type, favoritesOnly);
}
