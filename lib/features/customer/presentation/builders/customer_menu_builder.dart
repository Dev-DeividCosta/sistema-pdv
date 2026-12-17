import 'package:flutter/material.dart';

import '../../../../core/auth/access_control.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/models/app_menu_item.dart';
import '../../../../core/widgets/forms/form_mode.dart';
import '../../../itinerary/presentation/pages/itinerary_cities_page.dart';
import '../pages/customer_form_page.dart';
import '../pages/customer_list_page.dart';
import '../pages/customer_pending_page.dart';

abstract class CustomerMenuBuilder {
  List<AppMenuItem> getMenuItems(BuildContext context);
}

class CustomerMenuBuilderImpl implements CustomerMenuBuilder {
  const CustomerMenuBuilderImpl();

  @override
  List<AppMenuItem> getMenuItems(BuildContext context) {
    return [
      if (AccessControl.has(AppPermissions.createCustomers))
        AppMenuItem(
          title: 'Adicionar novo cliente',
          icon: Icons.person_add,
          color: AppMenuColors.customer,
          onTap: () => AccessControl.pushIfAllowed(
            context,
            AppPermissions.createCustomers,
            (_) => const CustomerFormPage(mode: AppFormMode.create),
          ),
        ),
      if (AccessControl.has(AppPermissions.viewItinerary))
        AppMenuItem(
          title: 'Listar clientes por cidade',
          icon: Icons.route,
          color: AppMenuColors.customer,
          onTap: () => AccessControl.pushIfAllowed(
            context,
            AppPermissions.viewItinerary,
            (_) => const ItineraryCitiesPage(),
          ),
        ),
      AppMenuItem(
        title: 'Listar todos os clientes',
        icon: Icons.list_alt,
        color: AppMenuColors.customer,
        onTap: () => AccessControl.pushIfAllowed(
          context,
          AppPermissions.viewAllCustomers,
          (_) => const CustomerListPage(),
        ),
      ),
      AppMenuItem(
        title: 'Acompanhamento de pendências',
        icon: Icons.track_changes_rounded,
        color: AppMenuColors.customer,
        onTap: () => AccessControl.pushIfAllowed(
          context,
          AppPermissions.viewPendingCustomers,
          (_) => const CustomerPendingPage(),
        ),
      ),
    ];
  }
}
