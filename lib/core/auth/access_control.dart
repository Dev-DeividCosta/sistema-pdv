import 'package:flutter/material.dart';

import '../../features/auth/presentation/access_blocked_screen.dart';

class AppRoles {
  AppRoles._();

  static const salesperson = 'salesperson';
  static const collector = 'collector';
  static const administrator = 'administrator';

  static String normalize(String? value, {bool isAdmin = false}) {
    if (isAdmin) return administrator;
    switch (value?.trim().toLowerCase()) {
      case 'collector':
      case 'cobrador':
        return collector;
      case 'administrator':
      case 'admin':
      case 'manager':
        return administrator;
      default:
        return salesperson;
    }
  }

  static String label(String role) {
    switch (normalize(role)) {
      case collector:
        return 'Cobrador';
      case administrator:
        return 'Administrador';
      default:
        return 'Vendedor';
    }
  }
}

class AppPermissions {
  AppPermissions._();

  static const viewCustomers = 'customers.view';
  static const viewAllCustomers = 'customers.view_all';
  static const viewPendingCustomers = 'customers.pending.view';
  static const createCustomers = 'customers.create';
  static const viewItinerary = 'itinerary.view';
  static const organizeItinerary = 'itinerary.organize';
  static const viewCustomerDetails = 'customer.details.view';
  static const editCustomer = 'customer.edit';
  static const sellFromCustomer = 'customer.sell';
  static const contactCustomer = 'customer.whatsapp';
  static const viewPurchaseList = 'customer.purchases.view';
  static const viewSaleDetail = 'sale.detail.view';
  static const createPayment = 'payment.create';
  static const viewProducts = 'products.view';
  static const viewProductDetails = 'products.details.view';
  static const manageProducts = 'products.manage';
  static const accessSalesMenu = 'sales.menu';
  static const viewFinancial = 'financial.view';
  static const accessCitiesMenu = 'cities.menu';
  static const accessPaymentMethods = 'payment_methods.menu';
  static const accessCompany = 'company.menu';
  static const accessEmployees = 'employees.menu';
  static const managePermissions = 'permissions.manage';

  static const labels = <String, String>{
    viewCustomers: 'Acessar clientes',
    viewAllCustomers: 'Listar todos os clientes',
    viewPendingCustomers: 'Acompanhamento de pendências',
    createCustomers: 'Adicionar novo cliente',
    viewItinerary: 'Acessar roteiro de viagens',
    organizeItinerary: 'Organizar roteiro de viagens',
    viewCustomerDetails: 'Visualizar detalhes do cliente',
    editCustomer: 'Editar cliente',
    sellFromCustomer: 'Vender pelos detalhes do cliente',
    contactCustomer: 'Conversar via WhatsApp',
    viewPurchaseList: 'Lista de compras do cliente',
    viewSaleDetail: 'Detalhes da venda',
    createPayment: 'Novo pagamento',
    viewProducts: 'Listar produtos cadastrados',
    viewProductDetails: 'Visualizar detalhes do produto',
    manageProducts: 'Gerenciar produtos',
    accessSalesMenu: 'Menu de vendas',
    viewFinancial: 'Controle financeiro',
    accessCitiesMenu: 'Menu de cidades',
    accessPaymentMethods: 'Formas de pagamento',
    accessCompany: 'Dados empresariais',
    accessEmployees: 'Funcionários',
    managePermissions: 'Permissões por cargo',
  };
}

class AccessContext {
  final String role;
  final Set<String> cityIds;

  const AccessContext({required this.role, this.cityIds = const {}});

  bool get isAdmin => role == AppRoles.administrator;

  bool has(String permission) {
    if (isAdmin) return true;
    return AccessControl.permissionsFor(role).contains(permission);
  }

  bool canAccessCity(String cityId) => isAdmin || cityIds.contains(cityId);
}

/// Permissões fixas incluídas no aplicativo, sem leitura ou escrita remota.
/// Para mudar estas regras, é necessário publicar uma nova versão do app.
class AccessControl {
  AccessControl._();

  static AccessContext current = const AccessContext(role: AppRoles.salesperson);

  static final Map<String, Set<String>> _offlinePermissions = {
    AppRoles.salesperson: Set.unmodifiable(<String>{
      AppPermissions.viewCustomers,
      AppPermissions.viewAllCustomers,
      AppPermissions.createCustomers,
      AppPermissions.viewItinerary,
      AppPermissions.organizeItinerary,
      AppPermissions.viewCustomerDetails,
      AppPermissions.sellFromCustomer,
      AppPermissions.contactCustomer,
      AppPermissions.viewProducts,
      AppPermissions.viewFinancial,
    }),
    AppRoles.collector: Set.unmodifiable(<String>{
      AppPermissions.viewCustomers,
      AppPermissions.viewAllCustomers,
      AppPermissions.createCustomers,
      AppPermissions.viewItinerary,
      AppPermissions.organizeItinerary,
      AppPermissions.viewCustomerDetails,
      AppPermissions.sellFromCustomer,
      AppPermissions.contactCustomer,
      AppPermissions.viewProducts,
      AppPermissions.viewPurchaseList,
      AppPermissions.viewSaleDetail,
      AppPermissions.createPayment,
      AppPermissions.viewFinancial,
    }),
    AppRoles.administrator: Set.unmodifiable(AppPermissions.labels.keys),
  };

  static Set<String> permissionsFor(String role) =>
      _offlinePermissions[AppRoles.normalize(role)] ?? const <String>{};

  /// Matriz somente para exibição; tanto o mapa quanto os conjuntos são imutáveis.
  static Map<String, Set<String>> get offlinePermissionMatrix =>
      Map.unmodifiable(_offlinePermissions);

  static void setSession({
    required String? employeeRole,
    required bool isAdmin,
    List<String> cityIds = const [],
  }) {
    current = AccessContext(
      role: AppRoles.normalize(employeeRole, isAdmin: isAdmin),
      cityIds: cityIds.toSet(),
    );
  }

  static bool has(String permission) => current.has(permission);

  static void pushBlocked(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AccessBlockedScreen()),
    );
  }

  static void pushIfAllowed(
    BuildContext context,
    String permission,
    WidgetBuilder builder,
  ) {
    if (!has(permission)) {
      pushBlocked(context);
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: builder));
  }
}
