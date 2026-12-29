import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/auth/access_control.dart';
import '../../../../core/models/app_menu_item.dart';
import '../../../../core/widgets/forms/form_mode.dart';
import '../pages/employee_form_page.dart';
import '../pages/employee_list_page.dart';
import '../pages/role_permissions_page.dart';

abstract class EmployeeMenuBuilder {
  List<AppMenuItem> getMenuItems(BuildContext context);
}

class EmployeeMenuBuilderImpl implements EmployeeMenuBuilder {
  const EmployeeMenuBuilderImpl();

  @override
  List<AppMenuItem> getMenuItems(BuildContext context) {
    // Menu de Funcionarios e exclusivo de quem tem accessEmployees (admin).
    if (!AccessControl.has(AppPermissions.accessEmployees)) {
      return const <AppMenuItem>[];
    }
    return [
      AppMenuItem(
        title: 'Adicionar novo funcionário',
        icon: Icons.person_add_alt_1,
        color: AppMenuColors.employees,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const EmployeeFormPage(
                mode: AppFormMode.create,
              ),
            ),
          );
        },
      ),
      AppMenuItem(
        title: 'Listar funcionários cadastrados',
        icon: Icons.list_alt,
        color: AppMenuColors.employees,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const EmployeeListPage(),
            ),
          );
        },
      ),
      AppMenuItem(
        title: 'Permissões por cargo',
        icon: Icons.admin_panel_settings_outlined,
        color: AppMenuColors.employees,
        onTap: () => AccessControl.pushIfAllowed(
          context,
          AppPermissions.managePermissions,
          (_) => const RolePermissionsPage(),
        ),
      ),
    ];
  }
}
