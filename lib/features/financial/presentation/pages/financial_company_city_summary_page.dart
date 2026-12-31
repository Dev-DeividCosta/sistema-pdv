import 'package:drift/drift.dart' show Variable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers/app_database_provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/navigation/app_app_bar.dart';
import '../../../../core/widgets/navigation/app_navigation_bar.dart';

const _cityCustomerCountColor = Color(0xFF80CBC4);
const _cityPendingCustomerCountColor = Color(0xFF62AAA5);
const _paymentMethodColors = [
  Color(0xFF72D6A8),
  Color(0xFF64B5F6),
  Color(0xFFFFC857),
  Color(0xFFB39DDB),
  Color(0xFF80CBC4),
  Color(0xFFFFAB91),
];

class FinancialCompanyCitySummaryPage extends ConsumerStatefulWidget {
  final DateTime startDate;
  final DateTime endDate;

  const FinancialCompanyCitySummaryPage({
    super.key,
    required this.startDate,
    required this.endDate,
  });

  @override
  ConsumerState<FinancialCompanyCitySummaryPage> createState() =>
      _FinancialCompanyCitySummaryPageState();
}

class _FinancialCompanyCitySummaryPageState
    extends ConsumerState<FinancialCompanyCitySummaryPage> {
  late Future<List<_CityFinancialSummary>> _summaryFuture;
  final TextEditingController _citySearchController = TextEditingController();
  String _citySearchQuery = '';

  @override
  void initState() {
    super.initState();
    _summaryFuture = _loadSummary();
  }

  Future<List<_CityFinancialSummary>> _loadSummary() async {
    final db = ref.read(appDatabaseProvider);
    await db.ensureSalesTables();
    await db.ensurePaymentTables();

    final start = DateTime(
      widget.startDate.year,
      widget.startDate.month,
      widget.startDate.day,
    );
    final endExclusive = DateTime(
      widget.endDate.year,
      widget.endDate.month,
      widget.endDate.day + 1,
    );
    final startIso = start.toUtc().toIso8601String();
    final endIso = endExclusive.toUtc().toIso8601String();

    final rows = await db.customSelect(
      '''
      WITH payments_before_period AS (
        SELECT p.sale_id, SUM(p.amount_cents) AS paid_cents
        FROM sale_payments p
        WHERE p.payment_status = 'completed'
          AND p.paid_at < ?
        GROUP BY p.sale_id
      ), current_completed_payments AS (
        SELECT sale_id, SUM(amount_cents) AS paid_cents
        FROM sale_payments
        WHERE payment_status = 'completed' AND amount_cents > 0
        GROUP BY sale_id
      ), outstanding_by_customer AS (
        SELECT s.customer_id,
               SUM(CASE
                 WHEN s.status IN ('returned') THEN 0
                 WHEN s.total_cents > COALESCE(cp.paid_cents, 0)
                   THEN s.total_cents - COALESCE(cp.paid_cents, 0)
                 ELSE 0
               END) AS outstanding_cents
        FROM sales s
        LEFT JOIN current_completed_payments cp ON cp.sale_id = s.id
        WHERE s.is_deleted = 0
        GROUP BY s.customer_id
      ), customers_by_city AS (
        SELECT c.city_id,
               COUNT(*) AS customer_count,
               SUM(CASE
                 WHEN COALESCE(oc.outstanding_cents, 0) > 0 THEN 1
                 ELSE 0
               END) AS pending_customer_count
        FROM customers c
        LEFT JOIN outstanding_by_customer oc ON oc.customer_id = c.id
        WHERE c.is_deleted = 0 AND c.city_id IS NOT NULL
        GROUP BY c.city_id
      ), opening_by_city AS (
        SELECT c.city_id,
               SUM(MAX(s.total_cents - COALESCE(pb.paid_cents, 0), 0))
                 AS carried_cents
        FROM sales s
        JOIN customers c ON c.id = s.customer_id AND c.is_deleted = 0
        LEFT JOIN payments_before_period pb ON pb.sale_id = s.id
        WHERE s.is_deleted = 0
          AND s.sold_at < ?
          AND s.status NOT IN ('returned')
          AND c.city_id IS NOT NULL
        GROUP BY c.city_id
      ), payments_until_period_end AS (
        SELECT p.sale_id, SUM(p.amount_cents) AS paid_cents
        FROM sale_payments p
        WHERE p.payment_status = 'completed'
          AND p.paid_at < ?
        GROUP BY p.sale_id
      ), sales_by_city AS (
        SELECT c.city_id,
               SUM(s.total_cents) AS sold_cents,
               SUM(CASE
                 WHEN s.status IN ('returned')
                   THEN MAX(
                     s.total_cents - COALESCE(pe.paid_cents, 0),
                     0
                   )
                 ELSE 0
               END) AS returned_cents
        FROM sales s
        JOIN customers c ON c.id = s.customer_id AND c.is_deleted = 0
        LEFT JOIN payments_until_period_end pe ON pe.sale_id = s.id
        WHERE s.is_deleted = 0
          AND s.sold_at >= ? AND s.sold_at < ?
          AND c.city_id IS NOT NULL
        GROUP BY c.city_id
      ), collections_by_city AS (
        SELECT c.city_id,
               SUM(p.amount_cents) AS collected_cents
        FROM sale_payments p
        JOIN sales s ON s.id = p.sale_id AND s.is_deleted = 0
        JOIN customers c ON c.id = s.customer_id AND c.is_deleted = 0
        WHERE p.payment_status = 'completed'
          AND p.paid_at >= ? AND p.paid_at < ?
          AND c.city_id IS NOT NULL
        GROUP BY c.city_id
      )
      SELECT ci.id AS city_id,
             ci.name AS city_name,
             ci.state AS state,
             COALESCE(cbc.customer_count, 0) AS customer_count,
             COALESCE(cbc.pending_customer_count, 0) AS pending_customer_count,
             COALESCE(ob.carried_cents, 0) AS carried_cents,
             COALESCE(sc.sold_cents, 0) AS sold_cents,
             COALESCE(cc.collected_cents, 0) AS collected_cents,
             COALESCE(sc.returned_cents, 0) AS returned_cents,
             COALESCE(ob.carried_cents, 0)
               + COALESCE(sc.sold_cents, 0)
               - COALESCE(cc.collected_cents, 0)
               - COALESCE(sc.returned_cents, 0) AS total_cents
      FROM cities ci
      LEFT JOIN customers_by_city cbc ON cbc.city_id = ci.id
      LEFT JOIN opening_by_city ob ON ob.city_id = ci.id
      LEFT JOIN sales_by_city sc ON sc.city_id = ci.id
      LEFT JOIN collections_by_city cc ON cc.city_id = ci.id
      WHERE ci.is_deleted = 0
      ORDER BY ci.name COLLATE NOCASE, ci.state COLLATE NOCASE
      ''',
      variables: [
        Variable<String>(startIso),
        Variable<String>(startIso),
        Variable<String>(endIso),
        Variable<String>(startIso),
        Variable<String>(endIso),
        Variable<String>(startIso),
        Variable<String>(endIso),
      ],
    ).get();

    final paymentMethodRows = await db.customSelect(
      '''
      SELECT c.city_id AS city_id,
             COALESCE(NULLIF(TRIM(pm.name), ''), 'Não informado') AS method_name,
             COALESCE(SUM(p.amount_cents), 0) AS amount_cents
      FROM sale_payments p
      JOIN sales s ON s.id = p.sale_id AND s.is_deleted = 0
      JOIN customers c ON c.id = s.customer_id AND c.is_deleted = 0
      LEFT JOIN payment_methods pm ON pm.id = p.payment_method_id
      WHERE p.payment_status = 'completed'
        AND p.paid_at >= ? AND p.paid_at < ?
        AND c.city_id IS NOT NULL
      GROUP BY c.city_id,
               lower(COALESCE(NULLIF(TRIM(pm.name), ''), 'Não informado'))
      ORDER BY c.city_id, amount_cents DESC, method_name COLLATE NOCASE
      ''',
      variables: [
        Variable<String>(startIso),
        Variable<String>(endIso),
      ],
    ).get();

    final paymentMethodsByCity =
        <String, Map<String, _PaymentMethodSummary>>{};
    for (final row in paymentMethodRows) {
      final cityId = row.read<String>('city_id');
      final methodName = row.read<String>('method_name');
      final methodKey = methodName.trim().toLowerCase();
      final amountCents = row.read<int>('amount_cents');

      final cityMethods = paymentMethodsByCity.putIfAbsent(
        cityId,
        () => <String, _PaymentMethodSummary>{},
      );
      final cityPrevious = cityMethods[methodKey];
      cityMethods[methodKey] = _PaymentMethodSummary(
        name: cityPrevious?.name ?? methodName,
        amountCents: (cityPrevious?.amountCents ?? 0) + amountCents,
      );
    }

    return rows.map((row) {
      final cityId = row.read<String>('city_id');
      final cityPaymentMethods =
          paymentMethodsByCity[cityId]?.values.toList(growable: false) ??
              const <_PaymentMethodSummary>[];
      return _CityFinancialSummary(
        name: row.read<String>('city_name'),
        state: row.read<String>('state'),
        customerCount: row.read<int>('customer_count'),
        pendingCustomerCount: row.read<int>('pending_customer_count'),
        paymentMethods: cityPaymentMethods,
        carriedCents: row.read<int>('carried_cents'),
        soldCents: row.read<int>('sold_cents'),
        collectedCents: row.read<int>('collected_cents'),
        returnedCents: row.read<int>('returned_cents'),
        totalCents: row.read<int>('total_cents'),
      );
    }).toList(growable: false);
  }

  Future<void> _refresh() async {
    final future = _loadSummary();
    setState(() => _summaryFuture = future);
    await future;
  }

  @override
  void dispose() {
    _citySearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      appBar: AppAppBar(
        title: _monthTitle(widget.startDate),
        backgroundColor: AppMenuColors.company,
      ),
      bottomNavigationBar: const AppNavigationBar(),
      body: RefreshIndicator.adaptive(
        onRefresh: _refresh,
        child: FutureBuilder<List<_CityFinancialSummary>>(
          future: _summaryFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator.adaptive());
            }
            if (snapshot.hasError) {
              return _SummaryMessage(
                message: 'Não foi possível carregar o resumo por cidade.',
                action: OutlinedButton.icon(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Tentar novamente'),
                ),
              );
            }

            final cities = snapshot.data ?? const <_CityFinancialSummary>[];
            if (cities.isEmpty) {
              return const _SummaryMessage(
                message: 'Nenhuma cidade cadastrada para exibir.',
              );
            }
            final sortedCities = [...cities]
              ..sort((a, b) {
                final nameOrder = _withoutDiacritics(a.name)
                    .compareTo(_withoutDiacritics(b.name));
                if (nameOrder != 0) return nameOrder;
                return _withoutDiacritics(a.state)
                    .compareTo(_withoutDiacritics(b.state));
              });
            final normalizedQuery = _withoutDiacritics(_citySearchQuery.trim());
            final filteredCities = sortedCities.where((city) {
              final searchableText = _withoutDiacritics(
                '${city.name} ${city.state}',
              );
              return searchableText.contains(normalizedQuery);
            }).toList(growable: false);
            final totalSold = cities.fold<int>(
              0,
              (total, city) => total + city.soldCents,
            );
            final totalCollected = cities.fold<int>(
              0,
              (total, city) => total + city.collectedCents,
            );
            final totalReturned = cities.fold<int>(
              0,
              (total, city) => total + city.returnedCents,
            );
            final totalCarried = cities.fold<int>(
              0,
              (total, city) => total + city.carriedCents,
            );
            final totalBalance = cities.fold<int>(
              0,
              (total, city) => total + city.totalCents,
            );
            final totalCustomers = cities.fold<int>(
              0,
              (total, city) => total + city.customerCount,
            );
            final totalPendingCustomers = cities.fold<int>(
              0,
              (total, city) => total + city.pendingCustomerCount,
            );
            final paymentMethodsByName = <String, _PaymentMethodSummary>{};
            for (final city in cities) {
              for (final method in city.paymentMethods) {
                final methodKey = method.name.trim().toLowerCase();
                final previous = paymentMethodsByName[methodKey];
                paymentMethodsByName[methodKey] = _PaymentMethodSummary(
                  name: previous?.name ?? method.name,
                  amountCents:
                      (previous?.amountCents ?? 0) + method.amountCents,
                );
              }
            }
            final totalPaymentMethods = paymentMethodsByName.values.toList()
              ..sort((a, b) => b.amountCents.compareTo(a.amountCents));

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 132),
                  children: [
                    TextField(
                      controller: _citySearchController,
                      onChanged: (value) =>
                          setState(() => _citySearchQuery = value),
                      decoration: InputDecoration(
                        hintText: 'Buscar cidade...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _citySearchQuery.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Limpar busca',
                                onPressed: () {
                                  _citySearchController.clear();
                                  setState(() => _citySearchQuery = '');
                                },
                                icon: const Icon(Icons.close),
                              ),
                        filled: true,
                        fillColor: Theme.of(context)
                            .colorScheme
                            .surfaceContainerLow,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _CompanyTotalCard(
                      carriedCents: totalCarried,
                      soldCents: totalSold,
                      collectedCents: totalCollected,
                      returnedCents: totalReturned,
                      totalCents: totalBalance,
                      customerCount: totalCustomers,
                      pendingCustomerCount: totalPendingCustomers,
                      paymentMethods: totalPaymentMethods,
                    ),
                    const SizedBox(height: 2),
                    if (filteredCities.isEmpty)
                      _SummaryMessage(
                        message:
                            'Nenhuma cidade encontrada para "${_citySearchQuery.trim()}".',
                      ),
                    for (final city in filteredCities)
                      _CitySummaryCard(city: city),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PaymentMethodSummary {
  final String name;
  final int amountCents;

  const _PaymentMethodSummary({
    required this.name,
    required this.amountCents,
  });
}

class _CityFinancialSummary {
  final String name;
  final String state;
  final int customerCount;
  final int pendingCustomerCount;
  final List<_PaymentMethodSummary> paymentMethods;
  final int carriedCents;
  final int soldCents;
  final int collectedCents;
  final int returnedCents;
  final int totalCents;

  const _CityFinancialSummary({
    required this.name,
    required this.state,
    required this.customerCount,
    required this.pendingCustomerCount,
    required this.paymentMethods,
    required this.carriedCents,
    required this.soldCents,
    required this.collectedCents,
    required this.returnedCents,
    required this.totalCents,
  });
}

class _CompanyTotalCard extends StatelessWidget {
  final int carriedCents;
  final int soldCents;
  final int collectedCents;
  final int returnedCents;
  final int totalCents;
  final int customerCount;
  final int pendingCustomerCount;
  final List<_PaymentMethodSummary> paymentMethods;

  const _CompanyTotalCard({
    required this.carriedCents,
    required this.soldCents,
    required this.collectedCents,
    required this.returnedCents,
    required this.totalCents,
    required this.customerCount,
    required this.pendingCustomerCount,
    required this.paymentMethods,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      color: colors.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.65)),
      ),
      elevation: 0,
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
                    Icons.business_outlined,
                    color: Color(0xFF27845C),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Total de todas as cidades',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _money(totalCents),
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
            _CityInfoRow(
              icon: Icons.people_alt_outlined,
              label: 'Total de clientes',
              value: '$customerCount',
              color: _cityCustomerCountColor,
            ),
            _CityInfoRow(
              icon: Icons.pending_actions,
              label: 'Clientes com pendências',
              value: '$pendingCustomerCount',
              color: _cityPendingCustomerCountColor,
            ),
            _CityInfoRow(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Tem vendido',
              value: _money(carriedCents),
              color: colors.onSurfaceVariant,
            ),
            _CityInfoRow(
              icon: Icons.point_of_sale_outlined,
              label: 'Vendeu',
              value: _money(soldCents),
              color: colors.onSurfaceVariant,
            ),
            _CityInfoRow(
              icon: Icons.call_received_rounded,
              label: 'Cobrou',
              value: _money(collectedCents),
              color: const Color(0xFF72D6A8),
              showDivider: paymentMethods.isEmpty,
            ),
            _PaymentMethodBreakdown(
              paymentMethods: paymentMethods,
              totalCents: collectedCents,
            ),
            _CityInfoRow(
              icon: Icons.assignment_return_outlined,
              label: 'Devolveu',
              value: _money(returnedCents),
              color: Colors.redAccent,
            ),
            _CityInfoRow(
              icon: Icons.account_balance_outlined,
              label: 'Total',
              value: _money(totalCents),
              color: const Color(0xFFFFC857),
              showDivider: false,
            ),
          ],
        ),
      ),
    );
  }
}

class _CitySummaryCard extends StatelessWidget {
  final _CityFinancialSummary city;

  const _CitySummaryCard({required this.city});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final state = city.state.trim();
    final cityTitle = state.isEmpty ? city.name : '${city.name}-$state';

    return Card(
      color: colors.surfaceContainerLow,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.65)),
      ),
      elevation: 0,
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
                    Icons.location_city_outlined,
                    color: Color(0xFF27845C),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cityTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Detalhes dessa cidade',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _money(city.totalCents),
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
            _CityInfoRow(
              icon: Icons.people_alt_outlined,
              label: 'Total de clientes',
              value: '${city.customerCount}',
              color: _cityCustomerCountColor,
            ),
            _CityInfoRow(
              icon: Icons.pending_actions,
              label: 'Clientes com pendências',
              value: '${city.pendingCustomerCount}',
              color: _cityPendingCustomerCountColor,
            ),
            _CityInfoRow(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Tem vendido',
              value: _money(city.carriedCents),
              color: colors.onSurfaceVariant,
            ),
            _CityInfoRow(
              icon: Icons.point_of_sale_outlined,
              label: 'Vendeu',
              value: _money(city.soldCents),
              color: colors.onSurfaceVariant,
            ),
            _CityInfoRow(
              icon: Icons.call_received_rounded,
              label: 'Cobrou',
              value: _money(city.collectedCents),
              color: const Color(0xFF72D6A8),
              showDivider: city.paymentMethods.isEmpty,
            ),
            _PaymentMethodBreakdown(
              paymentMethods: city.paymentMethods,
              totalCents: city.collectedCents,
            ),
            _CityInfoRow(
              icon: Icons.assignment_return_outlined,
              label: 'Devolveu',
              value: _money(city.returnedCents),
              color: Colors.redAccent,
            ),
            _CityInfoRow(
              icon: Icons.account_balance_outlined,
              label: 'Total',
              value: _money(city.totalCents),
              color: const Color(0xFFFFC857),
              showDivider: false,
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentMethodBreakdown extends StatelessWidget {
  final List<_PaymentMethodSummary> paymentMethods;
  final int totalCents;

  const _PaymentMethodBreakdown({
    required this.paymentMethods,
    required this.totalCents,
  });

  @override
  Widget build(BuildContext context) {
    if (paymentMethods.isEmpty) return const SizedBox.shrink();
    final orderedMethods = [...paymentMethods]
      ..sort((a, b) => b.amountCents.compareTo(a.amountCents));
    final positiveCount =
        orderedMethods.where((method) => method.amountCents > 0).length;
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (totalCents > 0 && positiveCount > 1) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    height: 4,
                    child: Row(
                      children: [
                        for (var i = 0; i < positiveCount; i++)
                          Expanded(
                            flex: orderedMethods[i].amountCents,
                            child: Container(
                              margin: EdgeInsets.only(
                                right: i == positiveCount - 1 ? 0 : 2,
                              ),
                              color: _paymentMethodColors[
                                  i % _paymentMethodColors.length],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < orderedMethods.length; i++)
                    _PaymentMethodChip(
                      name: orderedMethods[i].name,
                      amount: _money(orderedMethods[i].amountCents),
                      share: _paymentShare(
                        orderedMethods[i].amountCents,
                        totalCents,
                      ),
                      accentColor: _paymentMethodColors[
                          i % _paymentMethodColors.length],
                    ),
                ],
              ),
            ],
          ),
        ),
        Divider(height: 1, color: colors.outlineVariant.withValues(alpha: 0.45)),
      ],
    );
  }
}

class _PaymentMethodChip extends StatelessWidget {
  final String name;
  final String amount;
  final String share;
  final Color accentColor;

  const _PaymentMethodChip({
    required this.name,
    required this.amount,
    required this.share,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: accentColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            amount,
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            share,
            style: theme.textTheme.labelSmall?.copyWith(
              color: accentColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CityInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool showDivider;

  const _CityInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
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
              Icon(icon, size: 18, color: color),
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
                        color: color,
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

class _SummaryMessage extends StatelessWidget {
  final String message;
  final Widget? action;

  const _SummaryMessage({required this.message, this.action});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              if (action != null) ...[
                const SizedBox(height: 12),
                action!,
              ],
            ],
          ),
        ),
      );
}

String _monthTitle(DateTime date) {
  const months = [
    'jan.',
    'fev.',
    'mar.',
    'abr.',
    'mai.',
    'jun.',
    'jul.',
    'ago.',
    'set.',
    'out.',
    'nov.',
    'dez.',
  ];
  return 'Análise de ${months[date.month - 1]} de ${date.year}';
}

String _withoutDiacritics(String value) {
  var normalized = value.toLowerCase();
  const replacements = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ç': 'c', 'ñ': 'n',
  };
  for (final entry in replacements.entries) {
    normalized = normalized.replaceAll(entry.key, entry.value);
  }
  return normalized;
}

String _paymentShare(int amountCents, int totalCents) {
  if (totalCents <= 0) return '0%';
  final rounded = (amountCents / totalCents * 100).toStringAsFixed(1);
  if (rounded.endsWith('.0')) {
    return '${rounded.substring(0, rounded.length - 2)}%';
  }
  return '${rounded.replaceAll('.', ',')}%';
}

String _money(int cents) {
  final parts = (cents / 100).toStringAsFixed(2).split('.');
  final integer = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return 'R\$ $integer,${parts.last}';
}