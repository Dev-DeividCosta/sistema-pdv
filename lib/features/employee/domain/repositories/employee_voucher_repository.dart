import '../entities/employee_voucher.dart';

abstract class EmployeeVoucherRepository {
  Stream<List<EmployeeVoucherEntity>> watchVouchers(String employeeId);
  Future<void> saveVoucher(EmployeeVoucherEntity voucher);
  Future<void> deleteVoucher(String id);
}
