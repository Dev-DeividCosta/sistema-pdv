import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/models/app_menu_item.dart';
import '../../../../core/widgets/forms/form_mode.dart';
import '../pages/customer_pending_page.dart';
import '../../../itinerary/presentation/pages/itinerary_cities_page.dart';
import '../pages/customer_form_page.dart';
import '../pages/customer_list_page.dart';


abstract class CustomerMenuBuilder {
  List<AppMenuItem> getMenuItems(BuildContext context);
}

class CustomerMenuBuilderImpl implements CustomerMenuBuilder {
  const CustomerMenuBuilderImpl();

  @override
  List<AppMenuItem> getMenuItems(BuildContext context) {
    return [
      AppMenuItem(
        title: 'Adicionar novo cliente',
        icon: Icons.person_add,
        color: AppMenuColors.customer,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const CustomerFormPage(mode: AppFormMode.create),
            ),
          );
        },
      ),
      AppMenuItem(
        title: 'Listar clientes por cidade',
        icon: Icons.route,
        color: AppMenuColors.customer,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const ItineraryCitiesPage(),
            ),
          );
        },
      ),
      AppMenuItem(
        title: 'Listar todos os clientes',
        icon: Icons.list_alt,
        color: AppMenuColors.customer,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const CustomerListPage(),
            ),
          );
        },
      ),
      AppMenuItem(
        title: 'Acompanhamento de pendências',
        icon: Icons.track_changes_rounded,
        color: AppMenuColors.customer,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const CustomerPendingPage(),
            ),
          );
        },
      ),
    ];
  }
}
