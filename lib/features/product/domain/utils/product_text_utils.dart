class ProductTextUtils {
  ProductTextUtils._();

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
}
