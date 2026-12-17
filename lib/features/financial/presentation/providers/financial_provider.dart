import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers/app_database_provider.dart';
import '../../../employee/domain/entities/employee.dart';
import '../../../employee/presentation/providers/employee_provider.dart';
import '../../data/datasources/financial_local_datasource.dart';
import '../../data/repositories/financial_repository_impl.dart';
import '../../domain/entities/financial_city.dart';
import '../../domain/entities/financial_employee.dart';
import '../../domain/entities/financial_entry.dart';
import '../../domain/entities/financial_query.dart';
import '../../domain/repositories/financial_repository.dart';
import '../../domain/usecases/get_financial_report_usecase.dart';

final financialLocalDataSourceProvider = Provider<FinancialLocalDataSource>(
  (ref) => FinancialLocalDataSource(ref.watch(appDatabaseProvider)),
);

final financialRepositoryProvider = Provider<FinancialRepository>(
  (ref) => FinancialRepositoryImpl(ref.watch(financialLocalDataSourceProvider)),
);

final getFinancialReportUseCaseProvider = Provider<GetFinancialReportUseCase>(
  (ref) => GetFinancialReportUseCase(ref.watch(financialRepositoryProvider)),
);

final financialCitiesProvider = FutureProvider.autoDispose<List<FinancialCity>>(
  (ref) => ref.watch(financialRepositoryProvider).getCities(),
);

final financialSaleMonthsProvider = FutureProvider.autoDispose<List<DateTime>>(
  (ref) => ref.watch(financialLocalDataSourceProvider).getSaleMonths(),
);

final financialEmployeesProvider =
    FutureProvider.autoDispose<List<FinancialEmployee>>(
  (ref) async {
    final employees = await ref.watch(employeesStreamProvider.future);
    return employees
        .map((employee) {
          final nickname = employee.nickname?.trim() ?? '';
          final displayName = nickname.isEmpty
              ? employee.name
              : '$nickname - ${employee.name}';
          return FinancialEmployee(
            id: employee.id,
            name: displayName,
            type: EmployeeRole.label(employee.role),
          );
        })
        .toList(growable: false);
  },
);

final financialReportProvider = FutureProvider.autoDispose
    .family<FinancialReport, FinancialQuery>(
  (ref, query) => ref.watch(getFinancialReportUseCaseProvider)(query),
);
