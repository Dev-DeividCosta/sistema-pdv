import 'package:flutter/material.dart';

import '../../../../core/auth/access_control.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/hub/app_entity_hub_page.dart';
import '../../../../core/widgets/status_tag.dart';
import '../../../auth/presentation/access_blocked_screen.dart';
import '../../domain/entities/employee.dart';
import '../builders/employee_hub_menu_builder.dart';
import '../providers/employee_provider.dart';
import '../widgets/employee_link_code_section.dart';

class EmployeeHubPage extends StatelessWidget {
  final EmployeeEntity employee;
  final EmployeeHubMenuBuilder menuBuilder;

  const EmployeeHubPage({
    super.key,
    required this.employee,
    this.menuBuilder = const EmployeeHubMenuBuilderImpl(),
  });

  String _cpf(String? value) =>
      value == null || value.trim().isEmpty ? 'Não informado' : value;

  @override
  Widget build(BuildContext context) {
    // Detalhes de funcionario: somente quem gerencia funcionarios (admin).
    if (!AccessControl.has(AppPermissions.accessEmployees)) {
      return const AccessBlockedScreen();
    }
    return AppEntityHubPage<EmployeeEntity>(
      item: employee,
      title: 'Detalhes do Funcionário',
      appBarColor: AppMenuColors.employees,
      itemsProvider: employeesStreamProvider,
      idOf: (item) => item.id,
      menuItemsBuilder: menuBuilder.getMenuItems,
      previewBuilder: (_, currentEmployee) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF262626),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    currentEmployee.nickname?.isNotEmpty == true
                        ? '${currentEmployee.nickname}  •  ${currentEmployee.name}'
                        : currentEmployee.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                StatusTag(
                  text: currentEmployee.isActive ? 'Ativo' : 'Inativo',
                  color: currentEmployee.isActive
                      ? const Color(0xFF86C5A6)
                      : Colors.redAccent,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'CPF: ${_cpf(currentEmployee.taxId)}',
              style: TextStyle(color: Colors.grey[400], fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              'Email: ${currentEmployee.email?.isNotEmpty == true ? currentEmployee.email : 'Não informado'}',
              style: TextStyle(color: Colors.grey[400], fontSize: 16),
            ),
            EmployeeLinkCodeSection(employee: currentEmployee),
          ],
        ),
      ),
    );
  }
}
