import '../../../../core/utils/cpf_validator.dart';
import '../entities/customer.dart';
import '../repositories/customer_repository.dart';

class SaveCustomerUseCase {
  final CustomerRepository _repository;

  SaveCustomerUseCase(this._repository);

  Future<void> call(CustomerEntity customer) async {
    final name = _normalizeName(customer.name);
    if (name == null) {
      throw Exception('O nome do cliente é obrigatório.');
    }

    final rawTaxId = customer.taxId?.trim();
    String? taxId;
    if (rawTaxId != null && rawTaxId.isNotEmpty) {
      taxId = rawTaxId.replaceAll(RegExp(r'\D'), '');
      if (!CpfValidator.isValid(taxId)) {
        throw Exception('O CPF informado é inválido.');
      }
    }

    final normalizedCustomer = customer.copyWith(
      name: name,
      nickname: _normalizeName(customer.nickname),
      taxId: taxId,
      address: _normalizeName(customer.address),
      addressNumber: _normalizeOptional(customer.addressNumber)?.toUpperCase(),
      addressComplement: _normalizeName(customer.addressComplement),
      neighborhood: _normalizeName(customer.neighborhood),
      cityId: _normalizeOptional(customer.cityId),
      stateCode: _normalizeOptional(customer.stateCode)?.toUpperCase(),
      postalCode: _normalizeDigits(customer.postalCode),
      landlinePhone: _normalizeDigits(customer.landlinePhone),
      mobilePhone: _normalizeDigits(customer.mobilePhone),
      email: _normalizeOptional(customer.email)?.toLowerCase(),
      notes: _normalizeNotes(customer.notes),
    );

    await _repository.saveCustomer(normalizedCustomer);
  }

  /// Padroniza nomes como "maria da silva" para "Maria da Silva".
  static String? _normalizeName(String? value) {
    final normalized = _normalizeText(value);
    if (normalized == null) return null;

    const lowercaseParticles = {'da', 'das', 'de', 'do', 'dos', 'e'};
    final words = normalized.toLowerCase().split(' ');
    return words.asMap().entries.map((entry) {
      final word = entry.value;
      if (entry.key > 0 && lowercaseParticles.contains(word)) return word;
      return word.replaceAllMapped(RegExp(r"(^|[-'])([^-']+)"), (match) {
        final segment = match.group(2)!;
        return '${match.group(1)}${segment[0].toUpperCase()}${segment.substring(1)}';
      });
    }).join(' ');
  }

  /// Remove espaços externos e reduz sequências internas a um espaço.
  static String? _normalizeText(String? value) =>
      _normalizeOptional(value, collapseWhitespace: true);

  static String? _normalizeOptional(
    String? value, {
    bool collapseWhitespace = true,
  }) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return collapseWhitespace ? trimmed.replaceAll(RegExp(r'\s+'), ' ') : trimmed;
  }

  /// Capitaliza o começo de cada frase/linha sem mudar o restante do texto.
  static String? _normalizeNotes(String? value) {
    final normalized = _normalizeOptional(value, collapseWhitespace: false);
    if (normalized == null) return null;

    return normalized.replaceAllMapped(
      RegExp(r'(^|[.!?]\s+|\n\s*)([a-zà-ÿ])', caseSensitive: false),
      (match) => '${match.group(1)}${match.group(2)!.toUpperCase()}',
    );
  }

  /// Deixa somente dígitos nos campos de identificação e contato.
  static String? _normalizeDigits(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    return digits.isEmpty ? null : digits;
  }
}
