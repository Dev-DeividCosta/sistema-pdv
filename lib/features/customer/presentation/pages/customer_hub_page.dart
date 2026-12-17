import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/auth/access_control.dart';
import '../../../auth/presentation/access_blocked_screen.dart';
import '../../../../core/utils/input_formatters.dart';
import '../../../../core/widgets/hub/app_entity_hub_page.dart';
import '../../../../core/widgets/cards/app_customer_card.dart';
import '../../../../core/widgets/status_tag.dart';
import '../../domain/entities/customer.dart';
import '../builders/customer_hub_menu_builder.dart';
import '../providers/customer_form_provider.dart';

class CustomerHubPage extends StatelessWidget {
  final CustomerEntity customer;
  final CustomerHubMenuBuilder menuBuilder;
  final bool fromItinerary;

  const CustomerHubPage({
    super.key,
    required this.customer,
    this.menuBuilder = const CustomerHubMenuBuilderImpl(),
    this.fromItinerary = false,
  });

  String _formatTaxId(String? taxId) {
    if (taxId == null || taxId.trim().isEmpty) return 'Não informado';

    final clean = taxId.replaceAll(RegExp(r'\D'), '');
    if (clean.length == 11) {
      return '${clean.substring(0, 3)}.${clean.substring(3, 6)}.${clean.substring(6, 9)}-${clean.substring(9)}';
    }

    return taxId;
  }

  @override
  Widget build(BuildContext context) {
    if (!AccessControl.has(AppPermissions.viewCustomerDetails)) {
      return const AccessBlockedScreen();
    }
    return AppEntityHubPage<CustomerEntity>(
      item: customer,
      title: 'Detalhes do Cliente',
      appBarColor: AppMenuColors.customer,
      itemsProvider: customersStreamProvider,
      idOf: (item) => item.id,
      menuItemsBuilder: (context, currentCustomer) =>
          (fromItinerary
                  ? const CustomerHubMenuBuilderImpl(fromItinerary: true)
                  : menuBuilder)
              .getMenuItems(context, currentCustomer),
      previewBuilder: (context, currentCustomer) {
        return AppCustomerCard(
          name: currentCustomer.nickname != null &&
                  currentCustomer.nickname!.isNotEmpty
              ? '${currentCustomer.name} (${currentCustomer.nickname})'
              : currentCustomer.name,
          taxId: _formatTaxId(currentCustomer.taxId),
          phone: _formatPhone(
            currentCustomer.mobilePhone ?? currentCustomer.landlinePhone,
          ),
          onTap: null,
          showChevron: false,
          topTags: [
            StatusTag(
              text: currentCustomer.isActive ? 'Ativo' : 'Inativo',
              color: currentCustomer.isActive
                  ? const Color(0xFF86C5A6)
                  : Colors.redAccent,
            ),
          ],
        );
      },
    );
  }

  String _formatPhone(String? phone) {
    if (phone == null || phone.trim().isEmpty) return 'Não informado';
    return TelefoneInputFormatter.format(phone);
  }
}
