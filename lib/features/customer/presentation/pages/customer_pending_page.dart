import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers/app_database_provider.dart';
import '../../../../core/auth/access_control.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/list/app_grouped_list_page.dart';
import '../../../auth/presentation/access_blocked_screen.dart';
import '../providers/customer_form_provider.dart';
import 'customer_hub_page.dart';

class CustomerPendingPage extends ConsumerStatefulWidget {
  const CustomerPendingPage({super.key});

  @override
  ConsumerState<CustomerPendingPage> createState() => _CustomerPendingPageState();
}

class _CustomerPendingPageState extends ConsumerState<CustomerPendingPage> {
  AsyncValue<List<_PendingCustomer>> _pendingAsync = const AsyncLoading();

  @override
  void initState() {
    super.initState();
    if (AccessControl.has(AppPermissions.viewPendingCustomers)) _refresh();
  }

  Future<List<_PendingCustomer>> _loadPendingCustomers() async {
    final db = ref.read(appDatabaseProvider);
    await db.ensureSalesTables();
    final rows = await db.customSelect('''
      WITH payment_summary AS (
        SELECT sale_id, SUM(amount_cents) AS paid_cents,
               MAX(paid_at) AS last_payment_at
        FROM sale_payments
        WHERE payment_status = 'completed' AND amount_cents > 0
        GROUP BY sale_id
      ), customer_sales AS (
        SELECT s.customer_id, COUNT(*) AS purchase_count,
               SUM(CASE
                 WHEN s.status IN ('returned') THEN 0
                 WHEN s.total_cents > COALESCE(p.paid_cents, 0)
                   THEN s.total_cents - COALESCE(p.paid_cents, 0)
                 ELSE 0
               END) AS outstanding_cents,
               MIN(CASE
                 WHEN s.status NOT IN ('returned')
                      AND s.total_cents > COALESCE(p.paid_cents, 0)
                   THEN COALESCE(p.last_payment_at, s.sold_at)
                 ELSE NULL
               END) AS pending_reference_at
        FROM sales s
        LEFT JOIN payment_summary p ON p.sale_id = s.id
        WHERE s.is_deleted = 0
        GROUP BY s.customer_id
      )
      SELECT c.id AS customer_id, c.nickname AS customer_nickname,
             c.name AS customer_name,
             COALESCE(cs.purchase_count, 0) AS purchase_count,
             COALESCE(cs.outstanding_cents, 0) AS outstanding_cents,
             cs.pending_reference_at
      FROM customers c
      LEFT JOIN customer_sales cs ON cs.customer_id = c.id
      WHERE c.is_deleted = 0
      ORDER BY CASE WHEN COALESCE(cs.outstanding_cents, 0) > 0 THEN 0 ELSE 1 END,
               cs.pending_reference_at ASC,
               c.nickname COLLATE NOCASE, c.name COLLATE NOCASE
    ''').get();

    return rows.map((row) {
      final nickname = row.readNullable<String>('customer_nickname')?.trim() ?? '';
      final name = row.readNullable<String>('customer_name')?.trim() ?? '';
      final displayName = nickname.isEmpty
          ? (name.isEmpty ? 'Cliente não informado' : name)
          : name.isEmpty || nickname.toLowerCase() == name.toLowerCase()
              ? nickname
              : '$nickname - $name';
      return _PendingCustomer(
        customerId: row.read<String>('customer_id'),
        displayName: displayName,
        purchaseCount: row.read<int>('purchase_count'),
        outstandingCents: row.read<int>('outstanding_cents'),
        pendingReferenceAt: _parseDateTime(
          row.readNullable<String>('pending_reference_at'),
        ),
      );
    }).toList(growable: false);
  }

  Future<void> _refresh() async {
    if (mounted) setState(() => _pendingAsync = const AsyncLoading());
    try {
      final customers = await _loadPendingCustomers();
      if (mounted) setState(() => _pendingAsync = AsyncData(customers));
    } catch (error, stackTrace) {
      if (mounted) setState(() => _pendingAsync = AsyncError(error, stackTrace));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!AccessControl.has(AppPermissions.viewPendingCustomers)) {
      return const AccessBlockedScreen();
    }
    final customerEntities = ref.watch(customersStreamProvider).valueOrNull ?? const [];
    return AppGroupedListPage<_PendingCustomer>(
      title: 'Pendências',
      appBarColor: AppMenuColors.customer,
      searchHint: 'Buscar cliente por nome...',
      emptyMessage: 'Nenhum cliente cadastrado.',
      noResultsMessage: 'Nenhum cliente encontrado para',
      loadingErrorLabel: 'Erro ao carregar pendências',
      itemsAsync: _pendingAsync,
      searchFields: (customer) => [customer.displayName],
      useFullGroupKey: true,
      groupKey: (_) => 'Clientes',
      itemComparator: (first, second) {
        final firstPending = first.outstandingCents > 0 && first.pendingReferenceAt != null;
        final secondPending = second.outstandingCents > 0 && second.pendingReferenceAt != null;
        if (firstPending != secondPending) return firstPending ? -1 : 1;
        if (first.pendingReferenceAt == null && second.pendingReferenceAt != null) return 1;
        if (first.pendingReferenceAt != null && second.pendingReferenceAt == null) return -1;
        if (first.pendingReferenceAt != null && second.pendingReferenceAt != null) {
          final dateComparison = first.pendingReferenceAt!.compareTo(second.pendingReferenceAt!);
          if (dateComparison != 0) return dateComparison;
        }
        return first.displayName.toLowerCase().compareTo(second.displayName.toLowerCase());
      },
      groupComparator: (first, second) => first.compareTo(second),
      itemBuilder: (context, customer, index, totalItems) => _PendingCustomerTile(
        customer: customer,
        index: index,
        totalItems: totalItems,
        onTap: () {
          for (final entity in customerEntities) {
            if (entity.id == customer.customerId && mounted) {
              Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => CustomerHubPage(customer: entity)),
              );
              break;
            }
          }
        },
      ),
    );
  }
}

class _PendingCustomer {
  final String customerId;
  final String displayName;
  final int purchaseCount;
  final int outstandingCents;
  final DateTime? pendingReferenceAt;

  const _PendingCustomer({
    required this.customerId,
    required this.displayName,
    required this.purchaseCount,
    required this.outstandingCents,
    required this.pendingReferenceAt,
  });
}

class _PendingCustomerTile extends StatelessWidget {
  final _PendingCustomer customer;
  final int index;
  final int totalItems;
  final VoidCallback onTap;

  const _PendingCustomerTile({
    required this.customer,
    required this.index,
    required this.totalItems,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hasPending = customer.outstandingCents > 0 && customer.pendingReferenceAt != null;
    final pendingLabel = hasPending
        ? 'Última cobrança feita há ${_daysSince(customer.pendingReferenceAt!)}'
        : 'Sem pendência';
    return InkWell(
      onTap: onTap,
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
                children: [
                  Text(
                    customer.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    pendingLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }
}

String _daysSince(DateTime referenceDate) {
  final today = DateTime.now();
  final todayDate = DateTime(today.year, today.month, today.day);
  final referenceDay = DateTime(
    referenceDate.year,
    referenceDate.month,
    referenceDate.day,
  );
  final days = todayDate.difference(referenceDay).inDays.clamp(0, 1000000);
  return days == 1 ? '1 dia' : '$days dias';
}

DateTime? _parseDateTime(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  return DateTime.tryParse(value)?.toLocal();
}