import '../../../../core/utils/cpf_validator.dart';
import '../entities/customer.dart';
import '../repositories/customer_repository.dart';

class SaveCustomerUseCase {
  final CustomerRepository _repository;

  SaveCustomerUseCase(this._repository);

  Future<void> call(CustomerEntity customer) async {
    CustomerEntity customerToSave = customer;

    if (customer.taxId != null && customer.taxId!.trim().isNotEmpty) {
      
      if (!CpfValidator.isValid(customer.taxId)) {
        throw Exception('O CPF informado é inválido.');
      }

      final String numericTaxId = customer.taxId!.replaceAll(RegExp(r'\D'), '');
      customerToSave = customer.copyWith(taxId: numericTaxId);
    } else {
      customerToSave = customer.copyWith(taxId: null);
    }

    await _repository.saveCustomer(customerToSave);
  }
}