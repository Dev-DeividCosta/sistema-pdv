import '../entities/company.dart';
import '../repositories/company_repository.dart';

class SaveCompanyUseCase {
  final CompanyRepository _repository;

  SaveCompanyUseCase(this._repository);

  Future<void> call(CompanyEntity company) {
    final legalName = company.legalName.trim();
    if (legalName.isEmpty) {
      throw ArgumentError('A razão social é obrigatória.');
    }
    return _repository.saveCompany(company.copyWith(
      legalName: legalName,
      tradeName: _clean(company.tradeName),
      taxId: _clean(company.taxId),
      phone: _clean(company.phone),
      email: _clean(company.email),
      address: _clean(company.address),
      addressNumber: _clean(company.addressNumber),
      addressComplement: _clean(company.addressComplement),
      district: _clean(company.district),
      city: _clean(company.city),
      state: _clean(company.state)?.toUpperCase(),
      postalCode: _clean(company.postalCode),
    ));
  }

  String? _clean(String? value) {
    final cleaned = value?.trim();
    return cleaned == null || cleaned.isEmpty ? null : cleaned;
  }
}
