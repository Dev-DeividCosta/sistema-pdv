import 'package:flutter/material.dart';

import '../../../../core/auth/access_control.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/models/app_menu_item.dart';
import '../../../../core/widgets/menu/base_menu_page.dart';
import '../../../customer/presentation/pages/customer_pending_page.dart';
import 'financial_company_months_page.dart';
import 'financial_employee_report_page.dart';

class FinancialPeriodPage extends StatelessWidget {
  const FinancialPeriodPage({super.key});

  @override
  Widget build(BuildContext context) {
    final items = [
      AppMenuItem(
        title: 'Funcionários',
        icon: Icons.people_alt_outlined,
        color: AppMenuColors.company,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => const FinancialEmployeeReportPage(),
          ),
        ),
      ),
      AppMenuItem(
        title: 'Empresa',
        icon: Icons.business_outlined,
        color: AppMenuColors.company,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => const FinancialCompanyMonthsPage(),
          ),
        ),
      ),
      AppMenuItem(
        title: 'Acompanhamento de pendências',
        icon: Icons.track_changes_rounded,
        color: AppMenuColors.company,
        onTap: () => AccessControl.pushIfAllowed(
          context,
          AppPermissions.viewPendingCustomers,
          (_) => const CustomerPendingPage(),
        ),
      ),
    ];

    return BaseMenuPage(
      title: 'Controle Financeiro',
      appBarColor: AppMenuColors.company,
      items: items,
    );
  }
}
