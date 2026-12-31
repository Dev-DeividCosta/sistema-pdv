import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers/app_database_provider.dart';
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
    if (!AccessControl.has(AppPermissions.viewAllCustomers)) {
      return const AccessBlockedScreen();
    }
    final cities = ref.watch(citiesStreamProvider).valueOrNull ?? const <CityEntity>[];
    final cityNamesById = <String, String>{for (final city in cities) city.id: city.name};
    final customersAsync = ref.watch(customersStreamProvider);
    final billingStatusesAsync = ref.watch(_customerBillingStatusProvider);
    final billingStatuses =
        billingStatusesAsync.valueOrNull ?? const <String, _CustomerBillingStatus>{};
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
        final billingLabel = billingStatusesAsync.hasValue
            ? _billingLabel(billingStatuses[customer.id])
            : null;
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        displayName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (billingLabel != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          billingLabel,
                          style: TextStyle(
                            color: _billingLabelColor(billingLabel),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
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

const _customerBillingStatusQuery = '''
  WITH payment_summary AS (
    SELECT sale_id,
           SUM(amount_cents) AS paid_cents,
           MAX(paid_at) AS last_payment_at
    FROM sale_payments
    WHERE payment_status = 'completed'
    GROUP BY sale_id
  ), customer_sales AS (
    SELECT s.customer_id,
           COUNT(*) AS purchase_count,
           SUM(CASE
             WHEN s.status NOT IN ('returned')
                  AND s.total_cents > COALESCE(p.paid_cents, 0)
               THEN s.total_cents - COALESCE(p.paid_cents, 0)
             ELSE 0
           END) AS pending_amount_cents,
           MIN(CASE
             WHEN s.status NOT IN ('returned')
                  AND s.total_cents > COALESCE(p.paid_cents, 0)
               THEN COALESCE(p.last_payment_at, s.sold_at)
             ELSE NULL
           END) AS pending_reference_at
    FROM sales AS s
    LEFT JOIN payment_summary AS p ON p.sale_id = s.id
    WHERE s.is_deleted = 0
    GROUP BY s.customer_id
  )
  SELECT customer_id,
         COALESCE(purchase_count, 0) AS purchase_count,
         COALESCE(pending_amount_cents, 0) AS pending_amount_cents,
         pending_reference_at
  FROM customer_sales
''';

final _customerBillingStatusProvider =
    StreamProvider.autoDispose<Map<String, _CustomerBillingStatus>>((ref) async* {
  final db = ref.watch(appDatabaseProvider);
  final powerSyncDb = ref.watch(powerSyncDatabaseProvider);
  await db.ensureSalesTables();
  yield* powerSyncDb
      .watch(
        _customerBillingStatusQuery,
        triggerOnTables: const ['sales', 'sale_payments'],
      )
      .map((rows) => {
            for (final row in rows)
              row['customer_id'].toString(): _CustomerBillingStatus(
                purchaseCount: _billingAsInt(row['purchase_count']),
                pendingAmountCents: _billingAsInt(row['pending_amount_cents']),
                pendingReferenceAt: _billingDateTime(
                  row['pending_reference_at']?.toString(),
                ),
              ),
          });
});

class _CustomerBillingStatus {
  final int purchaseCount;
  final int pendingAmountCents;
  final DateTime? pendingReferenceAt;

  const _CustomerBillingStatus({
    required this.purchaseCount,
    required this.pendingAmountCents,
    required this.pendingReferenceAt,
  });
}

int _billingAsInt(Object? value) => value is num
    ? value.toInt()
    : int.tryParse(value?.toString() ?? '') ?? 0;

DateTime? _billingDateTime(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  return DateTime.tryParse(value)?.toLocal();
}

String _billingLabel(_CustomerBillingStatus? status) {
  if (status == null || status.pendingAmountCents <= 0) return 'Em dia';
  if (status.purchaseCount == 0 || status.pendingReferenceAt == null) {
    return 'Sem compras';
  }
  final today = DateTime.now();
  final todayDate = DateTime(today.year, today.month, today.day);
  final referenceDate = status.pendingReferenceAt!;
  final referenceDay = DateTime(
    referenceDate.year,
    referenceDate.month,
    referenceDate.day,
  );
  final days = todayDate.difference(referenceDay).inDays.clamp(0, 1000000);
  return 'Última cobrança há $days dias';
}

Color _billingLabelColor(String label) {
  if (label == 'Em dia') return const Color(0xFF9EE0BA);
  if (label == 'Sem compras') return const Color(0xFF9BD5F4);
  return const Color(0xFFFFD86B);
}
