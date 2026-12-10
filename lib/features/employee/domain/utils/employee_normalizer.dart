class EmployeeNormalizer {
  EmployeeNormalizer._();

  static String normalizePersonName(String value) {
    final words = value.trim().replaceAll(RegExp(r'\s+'), ' ').split(' ');
    return words
        .where((word) => word.isNotEmpty)
        .map((word) {
          final lower = word.toLowerCase();
          return lower.isEmpty
              ? lower
              : '${lower[0].toUpperCase()}${lower.substring(1)}';
        })
        .join(' ');
  }

  static String? normalizeOptionalText(String? value) {
    final normalized = value?.trim().replaceAll(RegExp(r'\s+'), ' ');
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  static String? normalizeTaxId(String? value) {
    final digits = value?.replaceAll(RegExp(r'\D'), '') ?? '';
    return digits.isEmpty ? null : digits;
  }
}
