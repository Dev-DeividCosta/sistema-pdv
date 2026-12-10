import 'package:drift/drift.dart' show Variable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers/app_database_provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/navigation/app_app_bar.dart';
import '../../../../core/widgets/navigation/app_navigation_bar.dart';
import '../../../employee/domain/entities/employee.dart';
import '../../../employee/presentation/pages/employee_hub_page.dart';
import '../../../employee/presentation/pages/employee_voucher_page.dart';
import '../../../employee/presentation/providers/employee_provider.dart';
import '../../../customer/domain/entities/customer.dart';
import '../../../customer/presentation/pages/customer_hub_page.dart';
import '../../../customer/presentation/providers/customer_form_provider.dart';
import '../../../sale/domain/entities/sale_status.dart';
import '../../../sale/presentation/pages/sale_detail_page.dart';
import '../../domain/entities/financial_entry.dart';
import '../../domain/entities/financial_employee.dart';
import '../../domain/entities/financial_query.dart';
import '../providers/financial_provider.dart';

class FinancialResultsPage extends ConsumerStatefulWidget {
  final FinancialQuery query;
  final String cityLabel;
  final String employeeLabel;
  final double commissionPercent;
  final double collectionCommissionPercent;
  final bool? cityMode;
  final bool companyMode;

  const FinancialResultsPage({
    super.key,
    required this.query,
    required this.cityLabel,
    required this.employeeLabel,
    this.commissionPercent = 10,
    this.collectionCommissionPercent = 10,
    this.cityMode,
    this.companyMode = false,
  });

  @override
  ConsumerState<FinancialResultsPage> createState() => _FinancialResultsPageState();
}

class _FinancialResultsPageState extends ConsumerState<FinancialResultsPage> {
  late Future<List<_CustomerPaymentRank>> _customerRankingFuture;

  @override
  void initState() {
    super.initState();
    _customerRankingFuture = _loadCustomerPaymentRanking(widget.query);
  }

  @override
  void didUpdateWidget(covariant FinancialResultsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) {
      _customerRankingFuture = _loadCustomerPaymentRanking(widget.query);
    }
  }

  Future<List<_CustomerPaymentRank>> _loadCustomerPaymentRanking(
    FinancialQuery query,
  ) async {
    final db = ref.read(appDatabaseProvider);
    await db.ensureSalesTables();
    final cityClause = query.cityId == null ? '' : 'AND c.city_id = ?';
    final rows = await db.customSelect(
      '''
      WITH payment_summary AS (
        SELECT sale_id,
               SUM(amount_centavos) AS paid_centavos,
               MAX(paid_at) AS last_payment_at
        FROM sale_payments
        WHERE payment_status = 'pagamento_concluido'
          AND amount_centavos > 0
        GROUP BY sale_id
      ), customer_sales AS (
        SELECT s.customer_id,
               COUNT(*) AS purchase_count,
               SUM(CASE
                 WHEN s.status IN ('returned', 'cancelled', 'cancelado') THEN 0
                 WHEN s.total_centavos > COALESCE(p.paid_centavos, 0)
                   THEN s.total_centavos - COALESCE(p.paid_centavos, 0)
                 ELSE 0
               END) AS outstanding_centavos,
               MIN(CASE
                 WHEN s.status NOT IN ('returned', 'cancelled', 'cancelado')
                      AND s.total_centavos > COALESCE(p.paid_centavos, 0)
                   THEN COALESCE(p.last_payment_at, s.sold_at)
                 ELSE NULL
               END) AS pending_reference_at,
               MIN(CASE
                 WHEN s.status NOT IN ('returned', 'cancelled', 'cancelado')
                      AND s.total_centavos > COALESCE(p.paid_centavos, 0)
                      AND p.last_payment_at IS NOT NULL
                   THEN p.last_payment_at
                 ELSE NULL
               END) AS pending_payment_reference_at
        FROM sales s
        LEFT JOIN payment_summary p ON p.sale_id = s.id
        WHERE s.is_deleted = 0
        GROUP BY s.customer_id
      )
      SELECT c.id AS customer_id,
             c.nickname AS customer_nickname,
             c.name AS customer_name,
             COALESCE(cs.purchase_count, 0) AS purchase_count,
             COALESCE(cs.outstanding_centavos, 0) AS outstanding_centavos,
             cs.pending_reference_at,
             cs.pending_payment_reference_at
      FROM customers c
      INNER JOIN customer_sales cs ON cs.customer_id = c.id
      WHERE c.is_deleted = 0
        AND cs.outstanding_centavos > 0
        $cityClause
      ORDER BY cs.pending_reference_at ASC,
               c.nickname COLLATE NOCASE,
               c.name COLLATE NOCASE
      ''',
      variables: [
        if (query.cityId != null) Variable<String>(query.cityId!),
      ],
    ).get();

    return rows.map((row) {
      final nickname = row.readNullable<String>('customer_nickname')?.trim() ?? '';
      final name = row.readNullable<String>('customer_name')?.trim() ?? '';
      final customerName = nickname.isEmpty
          ? (name.isEmpty ? 'Cliente não informado' : name)
          : name.isEmpty || nickname.toLowerCase() == name.toLowerCase()
              ? nickname
              : '$nickname — $name';
      final pendingReferenceAt =
          row.read<String>('pending_reference_at');
      final pendingPaymentReferenceAt =
          row.readNullable<String>('pending_payment_reference_at');
      return _CustomerPaymentRank(
        customerId: row.read<String>('customer_id'),
        customerName: customerName,
        purchaseCount: row.read<int>('purchase_count'),
        outstandingCentavos: row.read<int>('outstanding_centavos'),
        pendingReferenceAt: DateTime.parse(pendingReferenceAt).toLocal(),
        referenceIsPayment: pendingPaymentReferenceAt == pendingReferenceAt,
      );
    }).toList(growable: false);
  }

  Future<void> _refreshReportAndRanking() async {
    final rankingFuture = _loadCustomerPaymentRanking(widget.query);
    setState(() => _customerRankingFuture = rankingFuture);
    ref.invalidate(financialReportProvider(widget.query));
    await ref.read(financialReportProvider(widget.query).future);
    await rankingFuture;
  }

  @override
  Widget build(BuildContext context) {
    final isCityMode = widget.cityMode ?? widget.query.cityId != null;
    final report = ref.watch(financialReportProvider(widget.query));
    final employees = ref.watch(financialEmployeesProvider).valueOrNull ??
        const <FinancialEmployee>[];
    final employeeEntities = ref.watch(employeesStreamProvider).valueOrNull ??
        const <EmployeeEntity>[];
    final customerEntities = ref.watch(customersStreamProvider).valueOrNull ??
        const <CustomerEntity>[];
    FinancialEmployee? selectedEmployee;
    EmployeeEntity? selectedEmployeeEntity;
    if (widget.query.employeeId != null) {
      for (final employee in employees) {
        if (employee.id == widget.query.employeeId) {
          selectedEmployee = employee;
        }
      }
      for (final employee in employeeEntities) {
        if (employee.id == widget.query.employeeId) {
          selectedEmployeeEntity = employee;
          break;
        }
      }
    }
    final openEmployeeDetails = selectedEmployeeEntity == null
        ? null
        : () async {
            await Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => EmployeeHubPage(employee: selectedEmployeeEntity!),
              ),
            );
            if (!mounted) return;
            ref.invalidate(employeesStreamProvider);
            ref.invalidate(financialEmployeesProvider);
            ref.invalidate(financialReportProvider(widget.query));
          };
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      extendBody: true,
      appBar: AppAppBar(
        title: 'Resultado financeiro',
        backgroundColor: AppMenuColors.company,
      ),
      bottomNavigationBar: const AppNavigationBar(),
      body: RefreshIndicator.adaptive(
        onRefresh: _refreshReportAndRanking,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 132),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 4),
                        _SelectedEmployeeCard(
                          employeeType: widget.companyMode
                              ? 'Empresa'
                              : selectedEmployee?.type ??
                                  (widget.query.employeeId == null
                                      ? 'Funcionários'
                                      : widget.employeeLabel),
                          employeeName: widget.companyMode
                              ? 'Todas as vendas'
                              : selectedEmployee?.name ??
                                  (widget.query.employeeId == null
                                      ? 'Todos os funcionários'
                                      : 'Funcionário não encontrado'),
                          icon: widget.companyMode
                              ? Icons.business_outlined
                              : Icons.person_outline,
                          onTap: openEmployeeDetails,
                        ),
                        const SizedBox(height: 10),
                        _SelectedEmployeeCard(
                          employeeType: 'Cidade',
                          employeeName: widget.cityLabel,
                          icon: Icons.location_city_outlined,
                        ),
                        const SizedBox(height: 10),
                        _AppliedFiltersCard(
                          query: widget.query,
                        ),
                        const SizedBox(height: 18),
                        report.when(
                          skipLoadingOnRefresh: true,
                          skipLoadingOnReload: true,
                          loading: () => const _LoadingResults(),
                          error: (error, _) => _ErrorResults(
                            onRetry: () => ref.invalidate(financialReportProvider(widget.query)),
                          ),
                          data: (data) {
                            final sales = data.groups
                                .expand((group) => group.sales)
                                .toList(growable: false);
                            final employeesById = <String, EmployeeEntity>{
                              for (final employee in employeeEntities)
                                employee.id: employee,
                            };
                            final actualSales = sales
                                .where((sale) => sale.saleStatus != 'voucher')
                                .toList(growable: false);
                            final collectionCount = data.groups
                                .expand((group) => group.collections)
                                .length;
                            final commissionBaseCentavos = sales
                                .where((sale) =>
                                    sale.saleStatus != 'voucher' &&
                                    sale.saleStatus != SaleStatus.returned.value)
                                .fold<int>(0, (total, sale) => total + sale.amountCentavos);
                            final voucherTotalCentavos = sales
                                .where((sale) => sale.saleStatus == 'voucher')
                                .fold<int>(0, (total, sale) => total + sale.amountCentavos);
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                        _TotalCard(
                          totalCentavos: data.totalCentavos,
                          paidCentavos: data.collectedCentavos,
                          pendingCentavos: data.pendingCentavos,
                          netTotalCentavos: data.netTotalCentavos,
                          commissionPercent: selectedEmployeeEntity?.commissionPercent ??
                              widget.commissionPercent,
                          collectionCommissionPercent:
                              selectedEmployeeEntity?.collectionCommissionPercent ??
                                  widget.collectionCommissionPercent,
                          showCommission: !isCityMode && !widget.companyMode,
                          commissionBaseCentavos: commissionBaseCentavos,
                          collectionCommissionBaseCentavos: data.collectedCentavos,
                          voucherTotalCentavos: voucherTotalCentavos,
                          saleCount: actualSales.length,
                          collectionCount: collectionCount,
                          isSeller: (selectedEmployee?.type ?? widget.employeeLabel)
                                  .trim()
                                  .toLowerCase() ==
                              'vendedor',
                          isCollector: (selectedEmployee?.type ?? widget.employeeLabel)
                                  .trim()
                                  .toLowerCase() ==
                              'cobrador',
                          onCommissionTap: openEmployeeDetails,
                          statusTotals: data.statusTotals,
                          sales: sales,
                                ),
                                const SizedBox(height: 14),
                                FutureBuilder<List<_CustomerPaymentRank>>(
                                  future: _customerRankingFuture,
                                  builder: (context, rankingSnapshot) =>
                                      _CustomerPaymentRankingCard(
                                    customers: rankingSnapshot.data ?? const [],
                                    isLoading:
                                        rankingSnapshot.connectionState ==
                                            ConnectionState.waiting &&
                                        !rankingSnapshot.hasData,
                                    hasError: rankingSnapshot.hasError,
                                    onCustomerTap: (rank) {
                                      CustomerEntity? customer;
                                      for (final item in customerEntities) {
                                        if (item.id == rank.customerId) {
                                          customer = item;
                                          break;
                                        }
                                      }
                                      if (customer == null || !mounted) return;
                                      Navigator.of(context).push<void>(
                                        MaterialPageRoute<void>(
                                          builder: (_) => CustomerHubPage(customer: customer!),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(height: 25),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Lançamentos por dia',
                                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                    ),
                                    Text(
                                      '${data.groups.length} ${data.groups.length == 1 ? 'dia' : 'dias'}',
                                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                if (data.groups.isEmpty)
                                  const _EmptyResults()
                                else
                                  ...data.groups.map(
                                    (group) => Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: _DaySalesSection(
                                        group: group,
                                        employeesById: employeesById,
                                        showVoucherOwner: widget.query.employeeId == null,
                                        onVoucherReturn: () {
                                          if (!mounted) return;
                                          ref.invalidate(
                                            financialReportProvider(widget.query),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 8),
                                const _ResultsFootnote(),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerPaymentRank {
  final String customerId;
  final String customerName;
  final int purchaseCount;
  final int outstandingCentavos;
  final DateTime pendingReferenceAt;
  final bool referenceIsPayment;

  const _CustomerPaymentRank({
    required this.customerId,
    required this.customerName,
    required this.purchaseCount,
    required this.outstandingCentavos,
    required this.pendingReferenceAt,
    required this.referenceIsPayment,
  });
}

class _CustomerPaymentRankingCard extends StatefulWidget {
  final List<_CustomerPaymentRank> customers;
  final bool isLoading;
  final bool hasError;
  final ValueChanged<_CustomerPaymentRank> onCustomerTap;

  const _CustomerPaymentRankingCard({
    required this.customers,
    required this.isLoading,
    required this.hasError,
    required this.onCustomerTap,
  });

  @override
  State<_CustomerPaymentRankingCard> createState() =>
      _CustomerPaymentRankingCardState();
}

class _CustomerPaymentRankingCardState
    extends State<_CustomerPaymentRankingCard> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final filteredCustomers = widget.customers.where((customer) {
      return customer.customerName.toLowerCase().contains(_searchQuery);
    }).toList(growable: false);

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 15),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.track_changes_rounded, color: colors.primary, size: 21),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Acompanhamento de pendências',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (!widget.isLoading && !widget.hasError)
                Text(
                  '${widget.customers.length}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _searchQuery = value.trim().toLowerCase()),
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Buscar cliente por nome',
              hintStyle: TextStyle(color: Colors.grey),
              prefixIcon: const Icon(Icons.search, color: Colors.grey),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Limpar busca',
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    ),
              filled: true,
              fillColor: const Color(0xFF262626),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
          const SizedBox(height: 12),
          if (widget.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (widget.hasError)
            _message(context, 'Não foi possível carregar as pendências.')
          else if (filteredCustomers.isEmpty)
            _message(
              context,
              _searchQuery.isEmpty
                  ? 'Nenhum cliente com pendência em aberto.'
                  : 'Nenhum cliente encontrado para "$_searchQuery".',
            )
          else
            _buildCustomerList(context, filteredCustomers),
        ],
      ),
    );
  }

  Widget _buildCustomerList(
    BuildContext context,
    List<_CustomerPaymentRank> customers,
  ) {
    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    const rowHeight = 70.0;
    final visibleRows = customers.length < 3.5 ? customers.length.toDouble() : 3.5;

    return SizedBox(
      height: rowHeight * visibleRows,
      child: ListView.separated(
        padding: EdgeInsets.zero,
        itemCount: customers.length,
        separatorBuilder: (_, _) => Divider(
          height: 1,
          color: colors.outlineVariant.withValues(alpha: 0.55),
        ),
        itemBuilder: (context, index) {
            final customer = customers[index];
            return SizedBox(
              height: rowHeight,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => widget.onCustomerTap(customer),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              customer.customerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _customerLastPaymentLabel(customer),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _money(customer.outstandingCentavos),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.error,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Icon(
                            Icons.chevron_right,
                            color: colors.onSurfaceVariant,
                            size: 20,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
        },
      ),
    );
  }

  Widget _message(BuildContext context, String text) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
      ),
    );
  }
}

class _AppliedFiltersCard extends StatelessWidget {
  final FinancialQuery query;

  const _AppliedFiltersCard({required this.query});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.tune_rounded, size: 17, color: colors.primary),
              const SizedBox(width: 7),
              Text(
                'PERÍODO',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          _FilterLine(
            icon: Icons.date_range_outlined,
            text: '${_formatDate(query.startDate)} – ${_formatDate(query.endDate)}',
          ),
        ],
      ),
    );
  }
}

class _FilterLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _FilterLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      );
}

class _SelectedEmployeeCard extends StatelessWidget {
  final String employeeType;
  final String employeeName;
  final IconData icon;
  final VoidCallback? onTap;

  const _SelectedEmployeeCard({
    required this.employeeType,
    required this.employeeName,
    this.icon = Icons.person_outline,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final typeLabel = employeeType.trim().isEmpty
        ? 'TODOS OS TIPOS'
        : employeeType.toUpperCase();
    final nameLabel = employeeName.trim().isEmpty
        ? 'Funcionário não encontrado'
        : employeeName;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.55)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 17, color: colors.primary),
                  const SizedBox(width: 7),
                  Text(
                    typeLabel,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 11),
              _FilterLine(
                icon: icon == Icons.location_city_outlined
                    ? Icons.location_on_outlined
                    : Icons.badge_outlined,
                text: nameLabel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? detail;
  const _SummaryMetric({
    required this.icon,
    required this.label,
    required this.value,
    this.detail,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(11, 11, 10, 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.55),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 17, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            if (detail != null) ...[
              const SizedBox(height: 3),
              Text(
                detail!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      );
}

class _CommissionSummaryTile extends StatelessWidget {
  final String title;
  final double percent;
  final int amountCentavos;
  final VoidCallback? onTap;

  const _CommissionSummaryTile({
    required this.title,
    required this.percent,
    required this.amountCentavos,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final formattedPercent = percent
        .toStringAsFixed(percent == percent.roundToDouble() ? 0 : 2)
        .replaceAll('.', ',');
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(Icons.percent_rounded, color: colors.primary),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  '$title · $formattedPercent%',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _money(amountCentavos),
                style: TextStyle(
                  color: colors.onSurface,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  final int totalCentavos;
  final int paidCentavos;
  final int pendingCentavos;
  final int netTotalCentavos;
  final double commissionPercent;
  final double collectionCommissionPercent;
  final bool showCommission;
  final int commissionBaseCentavos;
  final int collectionCommissionBaseCentavos;
  final int voucherTotalCentavos;
  final int saleCount;
  final int collectionCount;
  final bool isSeller;
  final bool isCollector;
  final VoidCallback? onCommissionTap;
  final Map<String, FinancialStatusTotal> statusTotals;
  final List<FinancialEntry> sales;

  const _TotalCard({
    required this.totalCentavos,
    required this.paidCentavos,
    required this.pendingCentavos,
    required this.netTotalCentavos,
    required this.commissionPercent,
    required this.collectionCommissionPercent,
    required this.showCommission,
    required this.commissionBaseCentavos,
    required this.collectionCommissionBaseCentavos,
    required this.voucherTotalCentavos,
    required this.saleCount,
    required this.collectionCount,
    required this.isSeller,
    required this.isCollector,
    required this.onCommissionTap,
    required this.statusTotals,
    required this.sales,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showPercentages = !isSeller && !isCollector;
    final statuses = <({String label, int amount, Color color, String description})>[];
    var paidAmount = 0;
    var pendingAmount = 0;
    var pendingCount = 0;
    var hasPaymentStatus = false;
    final completedSales = sales.where(
      (sale) => sale.saleStatus == SaleStatus.paid.value && sale.pendingCentavos == 0,
    );
    final partialSales = sales.where(
      (sale) =>
          sale.pendingCentavos > 0 &&
          sale.paidCentavos > 0 &&
          sale.saleStatus != SaleStatus.returned.value,
    );
    for (final entry in statusTotals.entries) {
      final status = SaleStatus.fromValue(entry.key);
      final count = entry.value.saleCount;
      if (entry.key == 'voucher') {
        statuses.add((
          label: 'Vales / retiradas',
          amount: entry.value.amountCentavos.abs(),
          color: const Color(0xFFCE93D8),
          description: '${entry.value.saleCount} ${entry.value.saleCount == 1 ? 'vale' : 'vales'}',
        ));
        continue;
      }
      if (status == SaleStatus.paid || status == SaleStatus.pending) {
        hasPaymentStatus = true;
        paidAmount += entry.value.paidCentavos;
        pendingAmount += entry.value.pendingCentavos;
        if (status == SaleStatus.pending) pendingCount += entry.value.saleCount;
        continue;
      }
      statuses.add((
        label: status.label,
        amount: entry.value.amountCentavos,
        color: status.color,
        description: status == SaleStatus.returned
            ? '$count ${count == 1 ? 'produto' : 'produtos'}'
            : '$count ${count == 1 ? 'venda' : 'vendas'}',
      ));
    }

    if (hasPaymentStatus && (!isSeller || isCollector)) {
      statuses.add((
        label: 'Totalmente pago',
        amount: paidAmount,
        color: SaleStatus.paid.color,
        description:
            '${completedSales.length} ${completedSales.length == 1 ? 'produto' : 'produtos'}'
            '${partialSales.isNotEmpty ? ' · ${partialSales.length} parcial' : ''}',
      ));
      statuses.add((
        label: 'Falta cobrar',
        amount: pendingAmount,
        color: SaleStatus.pending.color,
        description: '$pendingCount ${pendingCount == 1 ? 'produto' : 'produtos'}',
      ));
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 19),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showCommission) ...[
            _CommissionSummaryTile(
              title: 'COMISSÃO PELAS VENDAS',
              percent: commissionPercent,
              amountCentavos: (commissionBaseCentavos * commissionPercent / 100).round() +
                  voucherTotalCentavos,
              onTap: onCommissionTap,
            ),
          ],
          if (showCommission && isCollector) ...[
            const SizedBox(height: 8),
            _CommissionSummaryTile(
              title: 'COMISSÃO PELAS COBRANÇAS',
              percent: collectionCommissionPercent,
              amountCentavos:
                  (collectionCommissionBaseCentavos * collectionCommissionPercent / 100)
                      .round(),
              onTap: onCommissionTap,
            ),
          ],
          if (statuses.isNotEmpty || collectionCount > 0) ...[
            const SizedBox(height: 17),
            Row(
              children: [
                Expanded(child: Divider(color: theme.colorScheme.outlineVariant, height: 1)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  child: Text(
                    'DETALHAMENTO',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                Expanded(child: Divider(color: theme.colorScheme.outlineVariant, height: 1)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _SummaryMetric(
                    icon: Icons.shopping_bag_outlined,
                    label: 'VENDEU',
                    value: _money(totalCentavos),
                    detail: '$saleCount ${saleCount == 1 ? 'produto vendido' : 'produtos vendidos'} no período',
                  ),
                ),
                if (!isSeller) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SummaryMetric(
                      icon: Icons.payments_outlined,
                      label: 'COBROU',
                      value: _money(paidCentavos),
                      detail: '$collectionCount ${collectionCount == 1 ? 'cobrança feita' : 'cobranças feitas'} no período',
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            if (statuses.isNotEmpty)
              LayoutBuilder(
              builder: (context, constraints) {
                final columns = statuses.length == 1 || constraints.maxWidth < 380 ? 1 : 2;
                final width = (constraints.maxWidth - (columns - 1) * 8) / columns;
                var percentageUsed = 0.0;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: statuses.asMap().entries.map((indexedEntry) {
                    final entry = indexedEntry.value;
                    final amount = entry.amount;
                    final rawPercentage =
                        totalCentavos == 0 ? 0.0 : (amount / totalCentavos) * 100;
                    final remainingPercentage =
                        (100.0 - percentageUsed).clamp(0.0, 100.0).toDouble();
                    final percentage = indexedEntry.key == statuses.length - 1
                        ? remainingPercentage
                        : rawPercentage.clamp(0.0, remainingPercentage).toDouble();
                    final shownPercentage = double.parse(percentage.toStringAsFixed(2));
                    percentageUsed += shownPercentage;
                    final share = shownPercentage / 100;
                    const statusTextColor = Colors.white;
                    final statusCardColor = Color.alphaBlend(
                      entry.color.withValues(alpha: 0.38),
                      const Color(0xFF171C22),
                    );
                    return SizedBox(
                      width: width,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(11, 10, 11, 9),
                        decoration: BoxDecoration(
                          color: statusCardColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: entry.color.withValues(alpha: 0.55)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: statusTextColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    entry.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelMedium?.copyWith(
                                      color: statusTextColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (showPercentages)
                                  Text(
                                    '${shownPercentage.toStringAsFixed(2).replaceAll('.', ',')}%',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: statusTextColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 7),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _money(amount),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: statusTextColor,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              entry.description,
                              style: theme.textTheme.labelSmall?.copyWith(color: statusTextColor),
                            ),
                            if (showPercentages) ...[
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: share,
                                  minHeight: 4,
                                  backgroundColor: statusTextColor.withValues(alpha: 0.18),
                                  valueColor: AlwaysStoppedAnimation<Color>(entry.color),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }).toList(growable: false),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _DaySalesSection extends StatelessWidget {
  final FinancialGroup group;
  final Map<String, EmployeeEntity> employeesById;
  final bool showVoucherOwner;
  final VoidCallback? onVoucherReturn;

  const _DaySalesSection({
    required this.group,
    required this.employeesById,
    required this.showVoucherOwner,
    required this.onVoucherReturn,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final actualSales = group.sales.where((s) => s.saleStatus != 'voucher');
    final returnedAmount = group.sales
        .where((s) => s.saleStatus == SaleStatus.returned.value)
        .fold<int>(0, (sum, s) => sum + s.amountCentavos);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.calendar_today_outlined, size: 16, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      group.label,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(left: 24),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (actualSales.isNotEmpty)
                      _DayMetricText(
                        label: '${actualSales.length} ${actualSales.length == 1 ? 'venda' : 'vendas'}',
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    if (actualSales.isNotEmpty)
                      _DayMetricText(
                        label: 'Total: ${_money(group.amountCentavos)}',
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    if (group.collections.isNotEmpty)
                      _DayMetricText(
                        label: '${group.collections.length} ${group.collections.length == 1 ? 'cobrança' : 'cobranças'}',
                        color: const Color(0xFF72D6A8),
                      ),
                    if (group.paidCentavos > 0)
                      _DayMetricText(
                        label: 'Totalmente pago: ${_money(group.paidCentavos)}',
                        color: const Color(0xFF72D6A8),
                      ),
                    if (group.pendingCentavos > 0)
                      _DayMetricText(
                        label: 'Falta cobrar: ${_money(group.pendingCentavos)}',
                        color: const Color(0xFFFFC857),
                      ),
                    if (returnedAmount > 0)
                      _DayMetricText(
                        label: 'Devolvido: ${_money(returnedAmount)}',
                        color: SaleStatus.returned.color,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ...group.sales.map(
          (sale) => _FinancialSaleCard(
            sale: sale,
            voucherEmployee: sale.employeeId == null
                ? null
                : employeesById[sale.employeeId],
            showVoucherOwner: showVoucherOwner,
            onVoucherReturn: onVoucherReturn,
          ),
        ),
        if (group.collections.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 10),
            child: Row(
              children: [
                Icon(Icons.payments_outlined, size: 16, color: theme.colorScheme.primary),
                const SizedBox(width: 7),
                Text(
                  'Cobranças recebidas',
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
          ...group.collections.map((collection) {
            final colors = Theme.of(context).colorScheme;
            final itemSummary = collection.itemsSummary.trim();
            final paymentMethod = collection.paymentMethod?.trim();
            return Card(
              color: colors.surfaceContainerLow,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.65)),
              ),
              elevation: 0,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: collection.saleId.isEmpty
                    ? null
                    : () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SaleDetailPage(saleId: collection.saleId),
                          ),
                        ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(15, 15, 15, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(0xFF72D6A8).withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(
                              Icons.call_received_rounded,
                              color: Color(0xFF27845C),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Pagamento recebido',
                                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Detalhes deste recebimento',
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _money(collection.amountCentavos),
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: const Color(0xFF27845C),
                                  fontWeight: FontWeight.w900,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 13),
                      Divider(height: 1, color: colors.outlineVariant.withValues(alpha: 0.75)),
                      const SizedBox(height: 5),
                      _CollectionInfoRow(
                        icon: Icons.person_outline_rounded,
                        label: 'Cliente',
                        value: collection.customerName,
                      ),
                      _CollectionInfoRow(
                        icon: Icons.badge_outlined,
                        label: 'Cobrador',
                        value: collection.collectorName,
                      ),
                      _CollectionInfoRow(
                        icon: Icons.inventory_2_outlined,
                        label: 'Produto',
                        value: itemSummary.isEmpty ? 'Não informado' : itemSummary,
                      ),
                      _CollectionInfoRow(
                        icon: Icons.payments_outlined,
                        label: 'Forma de pagamento',
                        value: paymentMethod?.isNotEmpty == true
                            ? paymentMethod!
                            : 'Não informado',
                      ),
                      _CollectionInfoRow(
                        icon: Icons.calendar_today_outlined,
                        label: 'Data do pagamento',
                        value: _formatDateTime(collection.paidAt),
                        showDivider: false,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}

class _CollectionInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool showDivider;

  const _CollectionInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: const Color(0xFF27845C)),
              const SizedBox(width: 9),
              SizedBox(
                width: 126,
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
        ),
        if (showDivider)
          Divider(height: 1, color: colors.outlineVariant.withValues(alpha: 0.45)),
      ],
    );
  }
}

class _DayMetricText extends StatelessWidget {
  final String label;
  final Color? color;

  const _DayMetricText({required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: effectiveColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: effectiveColor.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: effectiveColor,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _FinancialSaleCard extends StatelessWidget {
  final FinancialEntry sale;
  final EmployeeEntity? voucherEmployee;
  final bool showVoucherOwner;
  final VoidCallback? onVoucherReturn;

  const _FinancialSaleCard({
    required this.sale,
    this.voucherEmployee,
    this.showVoucherOwner = false,
    this.onVoucherReturn,
  });

  @override
  Widget build(BuildContext context) {
    if (sale.saleStatus == 'voucher') {
      const color = Color(0xFFCE93D8);
      return Card(
        color: color.withValues(alpha: 0.10),
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: color.withValues(alpha: 0.45)),
        ),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: voucherEmployee == null
              ? null
              : () async {
                  await Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => EmployeeVoucherPage(employee: voucherEmployee!),
                    ),
                  );
                  onVoucherReturn?.call();
                },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(Icons.receipt_long_outlined, color: color),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Vale',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(Icons.calendar_today_outlined, size: 14, color: color),
                            const SizedBox(width: 6),
                            Text(
                              _formatDate(sale.soldAt),
                              style: TextStyle(color: color.withValues(alpha: 0.9), fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _money(sale.amountCentavos.abs()),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: color,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              if (showVoucherOwner) ...[
                const SizedBox(height: 10),
                Text(
                  'Dono do vale: ${voucherEmployee?.name ?? 'Funcionário não informado'}',
                  style: TextStyle(
                    color: color.withValues(alpha: 0.95),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              if (sale.itemsSummary.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'OBSERVAÇÕES',
                        style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(sale.itemsSummary),
                    ],
                  ),
                ),
              ],
              ],
            ),
          ),
        ),
      );
    }
    final status = SaleStatus.fromValue(sale.saleStatus);
    final itemNames = sale.itemsSummary.trim();
    final extraItems = sale.itemCount > 2 ? ' e mais ${sale.itemCount - 2}' : '';
    final shortId = sale.saleId.length <= 8
        ? sale.saleId
        : sale.saleId.substring(sale.saleId.length - 8);

    return Card(
      color: status.color.withValues(alpha: 0.10),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: status.color.withValues(alpha: 0.55)),
      ),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: sale.saleId.isEmpty
            ? null
            : () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => SaleDetailPage(saleId: sale.saleId),
                  ),
                ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: AppMenuColors.sale.withValues(alpha: 0.15),
                          child: const Icon(Icons.person, color: AppMenuColors.sale, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            sale.customerName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Total: ${_money(sale.amountCentavos)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _saleInfoChip(
                      Icons.calendar_today_outlined,
                      _formatDateTime(sale.soldAt),
                    ),
                  ),
                  const SizedBox(width: 12),
                  _saleInfoChip(Icons.format_list_numbered, '${sale.installments}x'),
                ],
              ),
              if (status != SaleStatus.returned && sale.pendingCentavos > 0) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: _PaymentAmountLine(
                        label: 'Totalmente pago',
                        amountCentavos: sale.paidCentavos,
                        color: const Color(0xFF72D6A8),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: _PaymentAmountLine(
                        label: 'Falta cobrar',
                        amountCentavos: sale.pendingCentavos,
                        color: const Color(0xFFFFC857),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
              ],
              const SizedBox(height: 12),
              _saleInfoChip(
                Icons.shopping_bag_outlined,
                itemNames.isEmpty ? 'Itens da venda' : '$itemNames$extraItems',
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(color: Colors.white12, height: 1),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '#$shortId',
                    style: TextStyle(
                      color: Colors.grey[500],
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  _FinancialSaleStatusTag(status: sale.saleStatus),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentAmountLine extends StatelessWidget {
  final String label;
  final int amountCentavos;
  final Color color;

  const _PaymentAmountLine({
    required this.label,
    required this.amountCentavos,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule_outlined, size: 15, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              '$label: ${_money(amountCentavos)}',
              style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w800),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
}

class _FinancialSaleStatusTag extends StatelessWidget {
  final String status;

  const _FinancialSaleStatusTag({required this.status});

  @override
  Widget build(BuildContext context) {
    final definition = status.saleStatus;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: definition.color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        _displayStatusLabel(definition),
        style: TextStyle(
          color: definition.color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

Widget _saleInfoChip(IconData icon, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.grey[400]),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: TextStyle(color: Colors.grey[300], fontSize: 13),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

String _formatDateTime(DateTime value) =>
    '${_formatDate(value)} - ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

class _LoadingResults extends StatelessWidget {
  const _LoadingResults();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(top: 64),
        child: Center(child: CircularProgressIndicator.adaptive()),
      );
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Icon(Icons.search_off_rounded, size: 34, color: colors.onSurfaceVariant),
          const SizedBox(height: 10),
          Text(
            'Nenhuma venda encontrada',
            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            'Tente ajustar a cidade, as datas ou os status selecionados.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

class _ErrorResults extends StatelessWidget {
  final VoidCallback onRetry;

  const _ErrorResults({required this.onRetry});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const Text('Não foi possível carregar o resultado.'),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Tentar novamente'),
          ),
        ],
      );
}

class _ResultsFootnote extends StatelessWidget {
  const _ResultsFootnote();

  @override
  Widget build(BuildContext context) => Text(
        'Vendeu = valor registrado nas vendas. Cobrou = pagamentos concluídos. O saldo que falta cobrar continua em aberto.',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      );
}

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

String _customerLastPaymentLabel(_CustomerPaymentRank customer) {
  if (customer.purchaseCount == 0) return 'Ainda não comprou';
  final days = _daysSinceReference(customer.pendingReferenceAt);
  return 'Última cobrança feita há $days';
}

String _daysSinceReference(DateTime referenceDate) {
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

String _displayStatusLabel(SaleStatus status) {
  if (status == SaleStatus.pending) return 'Falta cobrar';
  return status.label;
}

String _money(int centavos) {
  final parts = (centavos / 100).toStringAsFixed(2).split('.');
  final integer = parts.first.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return 'R\$ $integer,${parts.last}';
}
