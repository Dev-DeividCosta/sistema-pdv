import '../../domain/entities/employee_voucher.dart';
import '../../domain/repositories/employee_voucher_repository.dart';
import '../datasources/employee_voucher_local_datasource.dart';

class EmployeeVoucherRepositoryImpl implements EmployeeVoucherRepository {
  final EmployeeVoucherLocalDataSource _dataSource;

  EmployeeVoucherRepositoryImpl(this._dataSource);

  @override
  Stream<List<EmployeeVoucherEntity>> watchVouchers(String employeeId) =>
      _dataSource
          .watchVouchers(employeeId)
          .map((models) => models.map((model) => model.toEntity()).toList(growable: false));

  @override
  Future<void> saveVoucher(EmployeeVoucherEntity voucher) =>
      _dataSource.saveVoucher(voucher);

  @override
  Future<void> deleteVoucher(String id) => _dataSource.deleteVoucher(id);
}
