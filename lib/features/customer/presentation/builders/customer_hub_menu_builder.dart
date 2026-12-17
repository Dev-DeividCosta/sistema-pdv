import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/auth/access_control.dart';
import '../../../../core/models/app_menu_item.dart';
import '../../domain/entities/customer.dart';
import '../pages/customer_form_page.dart';
import '../pages/customer_purchase_history_page.dart';
import '../../../../core/widgets/forms/form_mode.dart';
import '../../../sale/presentation/pages/sale_page.dart';

abstract class CustomerHubMenuBuilder {
  List<AppMenuItem> getMenuItems(BuildContext context, CustomerEntity customer);
}

class CustomerHubMenuBuilderImpl implements CustomerHubMenuBuilder {
  final bool fromItinerary;

  const CustomerHubMenuBuilderImpl({this.fromItinerary = false});

  void _pushIfAllowed(
    BuildContext context,
    String permission,
    WidgetBuilder builder,
  ) {
    AccessControl.pushIfAllowed(context, permission, builder);
  }

  // --- Feedback em SnackBar padronizado com o design do seu projeto ---
  void _showWarningSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).clearSnackBars(); // Limpa avisos anteriores
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
        ),
        backgroundColor: const Color(0xFF262626), // Mesmo fundo dos seus dialogs
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: Color(0xFFE2B93B), width: 1), // Borda de alerta dourada
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _launchWhatsApp(BuildContext context, String? phone) async {
    // Validação completa: nulo, apenas espaços ou sem dígitos suficientes
    final cleanPhone = phone?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';

    if (cleanPhone.isEmpty) {
      _showWarningSnackBar(context, 'Cliente não possui número de celular cadastrado.');
      return;
    }

    final formattedPhone = cleanPhone.startsWith('55') ? cleanPhone : '55$cleanPhone';
    final Uri url = Uri.parse('https://wa.me/$formattedPhone');

    try {
      final launched = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!launched && context.mounted) {
        _showWarningSnackBar(context, 'Não foi possível abrir o WhatsApp.');
      }
    } catch (_) {
      if (context.mounted) {
        _showWarningSnackBar(context, 'Erro ao tentar abrir o aplicativo do WhatsApp.');
      }
    }
  }

  @override
  List<AppMenuItem> getMenuItems(BuildContext context, CustomerEntity customer) {
    return [
      AppMenuItem(
        title: 'Visualizar',
        icon: Icons.visibility,
        color: const Color(0xFFB71C1C),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => CustomerFormPage(
                customer: customer,
                mode: AppFormMode.view,
              ),
            ),
          );
        },
      ),
      AppMenuItem(
        title: 'Editar',
        icon: Icons.edit,
        color: const Color(0xFFB71C1C),
        onTap: () => _pushIfAllowed(
          context,
          AppPermissions.editCustomer,
          (_) => CustomerFormPage(
            customer: customer,
            mode: AppFormMode.edit,
          ),
        ),
      ),
      AppMenuItem(
        title: 'Vender',
        icon: Icons.point_of_sale_outlined,
        color: AppMenuColors.sale,
        onTap: () => _pushIfAllowed(
          context,
          AppPermissions.sellFromCustomer,
          (_) => SalePage(
            initialCustomer: customer,
            lockAssignment: fromItinerary,
          ),
        ),
      ),
      AppMenuItem(
        title: 'Lista de compras',
        icon: Icons.shopping_bag_outlined,
        color: const Color(0xFF2D4B68),
        onTap: () => _pushIfAllowed(
          context,
          AppPermissions.viewPurchaseList,
          (_) => CustomerPurchaseHistoryPage(customer: customer),
        ),
      ),
      AppMenuItem(
        title: 'Conversar via WhatsApp',
        icon: Icons.chat,
        color: const Color(0xFF25D366),
        onTap: () {
          if (!AccessControl.has(AppPermissions.contactCustomer)) {
            AccessControl.pushBlocked(context);
            return;
          }
          _launchWhatsApp(context, customer.mobilePhone);
        },
      ),
    ];
  }
}
