import 'package:drift/drift.dart';
import '../../../../app/database/app_database.dart';
import '../../domain/entities/customer.dart';
import '../../domain/repositories/customer_repository.dart';
import '../datasources/customer_local_datasource.dart';
import '../models/customer_model.dart';

class CustomerRepositoryImpl implements CustomerRepository {
  final CustomerLocalDataSource _localDataSource;

  CustomerRepositoryImpl(this._localDataSource);

  @override
  Stream<List<CustomerEntity>> watchCustomers() {
    return _localDataSource.watchCustomers().map(
          (dbCustomers) => dbCustomers.map((c) => c.toEntity()).toList(),
        );
  }

  @override
  Future<void> saveCustomer(CustomerEntity customer) async {
    final companion = CustomersCompanion(
      id: Value(customer.id),
      name: Value(customer.name),
      nickname: Value(customer.nickname),
      taxId: Value(customer.taxId),
      address: Value(customer.address),
      addressNumber: Value(customer.addressNumber),
      addressComplement: Value(customer.addressComplement),
      neighborhood: Value(customer.neighborhood),
      cityId: Value(customer.cityId),
      stateCode: Value(customer.stateCode),
      postalCode: Value(customer.postalCode),
      landlinePhone: Value(customer.landlinePhone),
      mobilePhone: Value(customer.mobilePhone),
      email: Value(customer.email),
      notes: Value(customer.notes),
      isActive: Value(customer.isActive),
      isDeleted: const Value(false),
      createdAt: Value(customer.createdAt),
    );
    await _localDataSource.saveCustomer(companion);
  }

  @override
  Future<void> deleteCustomer(String id) async {
    await _localDataSource.deleteCustomer(id);
  }
}