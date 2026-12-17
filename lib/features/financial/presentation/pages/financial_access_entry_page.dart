import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/access_control.dart';
import '../../../auth/presentation/access_blocked_screen.dart';
import '../../../employee/domain/entities/employee.dart';
import '../../../employee/presentation/providers/employee_provider.dart';
import 'financial_employee_report_page.dart';
import 'financial_period_page.dart';

class FinancialAccessEntryPage extends ConsumerWidget {
  final bool isAdmin;

  const FinancialAccessEntryPage({super.key, required this.isAdmin});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (isAdmin || AccessControl.current.isAdmin) {
      return const FinancialPeriodPage();
    }

    final employeeAsync = ref.watch(currentEmployeeProvider);
    return employeeAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => const AccessBlockedScreen(
        message: 'Não foi possível confirmar seu perfil financeiro.',
      ),
      data: (employee) {
        if (employee == null || !employee.isActive) {
          return const AccessBlockedScreen(
            message: 'É necessário ter um cadastro ativo de funcionário para acessar este relatório.',
          );
        }

        final isEmployeeRole = employee.role == EmployeeRole.salesperson ||
            employee.role == EmployeeRole.collector;
        if (!isEmployeeRole) {
          return const AccessBlockedScreen(
            message: 'Este perfil não tem uma rota de relatório financeiro disponível.',
          );
        }
        if (employee.cityIds.isEmpty) {
          return const AccessBlockedScreen(
            message: 'Nenhuma cidade está atribuída ao seu perfil. Peça ao administrador para revisar seu cadastro.',
          );
        }

        return FinancialEmployeeReportPage(
          restrictedEmployeeId: employee.id,
          restrictedCityIds: employee.cityIds,
        );
      },
    );
  }
}