import '../../domain/entities/employee.dart';
import '../../domain/repositories/employee_repository.dart';
import '../datasources/employee_local_datasource.dart';
import '../models/employee_model.dart';

class EmployeeRepositoryImpl implements EmployeeRepository {
  final EmployeeLocalDataSource _localDataSource;

  EmployeeRepositoryImpl(this._localDataSource);

  @override
  Stream<List<EmployeeEntity>> watchEmployees() => _localDataSource
      .watchEmployees()
      .map((items) => items.map((item) => item.toEntity()).toList(growable: false));

  @override
  Future<void> saveEmployee(EmployeeEntity employee) =>
      _localDataSource.saveEmployee(
        EmployeeModel(
          id: employee.id,
          name: employee.name,
          email: employee.email,
          nickname: employee.nickname,
          taxId: employee.taxId,
          cityIds: employee.cityIds,
          isActive: employee.isActive,
          createdAt: employee.createdAt,
          commissionPercent: employee.commissionPercent,
          collectionCommissionPercent: employee.collectionCommissionPercent,
          role: employee.role,
        ),
      );
}
