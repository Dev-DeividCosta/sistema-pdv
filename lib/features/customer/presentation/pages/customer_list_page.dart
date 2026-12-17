import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/auth/access_control.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/forms/form_mode.dart';
import '../../../../core/widgets/list/app_grouped_list_page.dart';
import '../../../../core/widgets/status_tag.dart';
import '../../../city/domain/entities/city.dart';
import '../../../city/presentation/providers/city_form_provider.dart';
import '../../../auth/presentation/access_blocked_screen.dart';
import '../../domain/entities/customer.dart';
import '../providers/customer_form_provider.dart';
import 'customer_form_page.dart';
import 'customer_hub_page.dart';

class CustomerListPage extends ConsumerStatefulWidget {
  const CustomerListPage({super.key});

  @override
  ConsumerState<CustomerListPage> createState() => _CustomerListPageState();
}

class _CustomerListPageState extends ConsumerState<CustomerListPage> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    if (!AccessControl.current.isAdmin ||
        !AccessControl.has(AppPermissions.viewAllCustomers)) {
      return const AccessBlockedScreen();
    }
    final cities = ref.watch(citiesStreamProvider).valueOrNull ?? const <CityEntity>[];
    final cityNamesById = <String, String>{for (final city in cities) city.id: city.name};
    final customersAsync = ref.watch(customersStreamProvider);
    final filteredCustomersAsync = customersAsync.whenData(
      (customers) => customers.where((customer) => customer.isActive != _showArchived).toList(),
    );

    return AppGroupedListPage<CustomerEntity>(
      title: _showArchived ? 'Arquivo de Clientes' : 'Lista de Clientes',
      appBarColor: AppMenuColors.customer,
      searchHint: 'Buscar por nome, apelido ou cidade...',
      emptyMessage: _showArchived ? 'Nenhum cliente arquivado.' : 'Nenhum cliente ativo cadastrado.',
      noResultsMessage: 'Nenhum cliente encontrado para',
      loadingErrorLabel: 'Erro ao carregar clientes',
      itemsAsync: filteredCustomersAsync,
      header: _buildArchiveSelector(customersAsync.valueOrNull ?? const <CustomerEntity>[]),
      actionLabel: 'Cliente',
      actionBackgroundColor: AppMenuColors.customer,
      searchFields: (customer) => [
        customer.name,
        customer.nickname ?? '',
        cityNamesById[customer.cityId] ?? '',
      ],
      groupKey: (customer) => customer.name,
      onAdd: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CustomerFormPage(mode: AppFormMode.create)),
      ),
      itemBuilder: (context, customer, index, totalItems) {
        final displayName = customer.nickname != null && customer.nickname!.isNotEmpty
            ? '${customer.nickname} - ${customer.name}'
            : customer.name;
        return InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => CustomerHubPage(customer: customer)),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
            decoration: BoxDecoration(
              border: Border(
                bottom: index < totalItems - 1
                    ? BorderSide(color: Colors.grey.withValues(alpha: 0.1))
                    : BorderSide.none,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                StatusTag(
                  text: customer.isActive ? 'Ativo' : 'Arquivado',
                  color: customer.isActive ? const Color(0xFF86C5A6) : Colors.redAccent,
                ),
                const SizedBox(width: 12),
                const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildArchiveSelector(List<CustomerEntity> customers) {
    final activeCount = customers.where((customer) => customer.isActive).length;
    final archivedCount = customers.length - activeCount;

    return SegmentedButton<bool>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment<bool>(
          value: false,
          icon: const Icon(Icons.people_alt_outlined, size: 18),
          label: Text('Ativos ($activeCount)'),
        ),
        ButtonSegment<bool>(
          value: true,
          icon: const Icon(Icons.archive_outlined, size: 18),
          label: Text('Inativos ($archivedCount)'),
        ),
      ],
      selected: {_showArchived},
      onSelectionChanged: (selection) => setState(() => _showArchived = selection.first),
    );
  }
}
