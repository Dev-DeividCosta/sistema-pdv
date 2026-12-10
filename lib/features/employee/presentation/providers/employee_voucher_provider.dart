import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers/app_database_provider.dart';
import '../../data/datasources/employee_voucher_local_datasource.dart';
import '../../data/repositories/employee_voucher_repository_impl.dart';
import '../../domain/entities/employee_voucher.dart';
import '../../domain/repositories/employee_voucher_repository.dart';

final employeeVoucherDataSourceProvider =
    Provider<EmployeeVoucherLocalDataSource>(
  (ref) => EmployeeVoucherLocalDataSource(
    ref.watch(appDatabaseProvider),
    ref.watch(powerSyncDatabaseProvider),
  ),
);

final employeeVoucherRepositoryProvider = Provider<EmployeeVoucherRepository>(
  (ref) => EmployeeVoucherRepositoryImpl(
    ref.watch(employeeVoucherDataSourceProvider),
  ),
);

final employeeVouchersProvider =
    StreamProvider.autoDispose.family<List<EmployeeVoucherEntity>, String>(
  (ref, employeeId) =>
      ref.watch(employeeVoucherRepositoryProvider).watchVouchers(employeeId),
);
