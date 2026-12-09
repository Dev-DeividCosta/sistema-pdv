import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/models/app_menu_item.dart';
import '../../../../core/widgets/forms/form_mode.dart';
import '../../domain/entities/city.dart';
import '../pages/city_form_page.dart';

abstract class CityHubMenuBuilder {
  List<AppMenuItem> getMenuItems(BuildContext context, CityEntity city);
}

class CityHubMenuBuilderImpl implements CityHubMenuBuilder {
  const CityHubMenuBuilderImpl();

  @override
  List<AppMenuItem> getMenuItems(BuildContext context, CityEntity city) {
    return [
      AppMenuItem(
        title: 'Visualizar',
        icon: Icons.visibility,
        color: AppMenuColors.city,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CityFormPage(
                city: city,
                mode: AppFormMode.view,
              ),
            ),
          );
        },
      ),
      AppMenuItem(
        title: 'Editar',
        icon: Icons.edit,
        color: AppMenuColors.city,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CityFormPage(
                city: city,
                mode: AppFormMode.edit,
              ),
            ),
          );
        },
      ),
    ];
  }
}
