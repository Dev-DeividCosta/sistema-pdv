import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../employee/domain/entities/employee.dart';
import '../../../employee/presentation/providers/employee_provider.dart';
import 'financial_employee_report_page.dart';
import 'financial_period_page.dart';

class FinancialAccessEntryPage extends ConsumerWidget {
  final bool isAdmin;

  const FinancialAccessEntryPage({super.key, required this.isAdmin});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (isAdmin) return const FinancialPeriodPage();

    final employeeAsync = ref.watch(currentEmployeeProvider);
    return employeeAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => const FinancialPeriodPage(),
      data: (employee) {
        if (employee == null || !employee.isActive) {
          return const FinancialPeriodPage();
        }

        final isSalesRole = employee.role == EmployeeRole.salesperson ||
            employee.role == EmployeeRole.collector;
        if (!isSalesRole) return const FinancialPeriodPage();

        return FinancialEmployeeReportPage(
          restrictedEmployeeId: employee.id,
          restrictedCityIds: employee.cityIds,
        );
      },
    );
  }
}