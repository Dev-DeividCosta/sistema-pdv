class CityNameUtils {
  CityNameUtils._();

  static String normalizeForSave(String value) {
    final words = value.trim().replaceAll(RegExp(r'\s+'), ' ').split(' ');
    return words
        .where((word) => word.isNotEmpty)
        .map((word) {
          final lowerWord = word.toLowerCase();
          return lowerWord[0].toUpperCase() + lowerWord.substring(1);
        })
        .join(' ');
  }

  static String sortKey(String value) {
    final lowerValue = value.trim().toLowerCase();
    return lowerValue
        .replaceAll(RegExp(r'[áàãâä]'), 'a')
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[íìîï]'), 'i')
        .replaceAll(RegExp(r'[óòõôö]'), 'o')
        .replaceAll(RegExp(r'[úùûü]'), 'u')
        .replaceAll('ç', 'c');
  }

  static int compare(String first, String second) {
    return sortKey(first).compareTo(sortKey(second));
  }

  static String groupKey(String value) {
    final normalized = sortKey(value);
    return normalized.isEmpty ? '#' : normalized[0].toUpperCase();
  }
}
