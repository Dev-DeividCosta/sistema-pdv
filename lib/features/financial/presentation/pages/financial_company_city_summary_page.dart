import 'package:drift/drift.dart' show Variable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers/app_database_provider.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/navigation/app_app_bar.dart';
import '../../../../core/widgets/navigation/app_navigation_bar.dart';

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
      WITH paid_by_sale AS (
        SELECT sale_id, SUM(amount_centavos) AS paid_centavos
        FROM sale_payments
        WHERE payment_status = 'pagamento_concluido'
        GROUP BY sale_id
      ), sales_by_city AS (
        SELECT c.city_id,
               SUM(CASE
                 WHEN s.status NOT IN ('returned', 'cancelled', 'cancelado')
                   THEN s.total_centavos
                 ELSE 0
               END) AS sold_centavos,
               SUM(CASE
                 WHEN s.status IN ('returned', 'cancelled', 'cancelado')
                   THEN s.total_centavos
                 ELSE 0
               END) AS returned_centavos,
               SUM(CASE
                 WHEN s.status NOT IN ('returned', 'cancelled', 'cancelado')
                   THEN MAX(s.total_centavos - COALESCE(p.paid_centavos, 0), 0)
                 ELSE 0
               END) AS pending_centavos,
               SUM(CASE
                 WHEN s.status NOT IN ('returned', 'cancelled', 'cancelado')
                   THEN 1
                 ELSE 0
               END) AS sale_count
        FROM sales s
        JOIN customers c ON c.id = s.customer_id AND c.is_deleted = 0
        LEFT JOIN paid_by_sale p ON p.sale_id = s.id
        WHERE s.is_deleted = 0
          AND s.sold_at >= ? AND s.sold_at < ?
          AND c.city_id IS NOT NULL
        GROUP BY c.city_id
      ), collections_by_city AS (
        SELECT c.city_id, SUM(p.amount_centavos) AS collected_centavos
        FROM sale_payments p
        JOIN sales s ON s.id = p.sale_id AND s.is_deleted = 0
        JOIN customers c ON c.id = s.customer_id AND c.is_deleted = 0
        WHERE p.payment_status = 'pagamento_concluido'
          AND p.paid_at >= ? AND p.paid_at < ?
          AND c.city_id IS NOT NULL
        GROUP BY c.city_id
      )
      SELECT ci.id AS city_id,
             ci.nome AS city_name,
             ci.estado AS state,
             COALESCE(sc.sold_centavos, 0) AS sold_centavos,
             COALESCE(cc.collected_centavos, 0) AS collected_centavos,
             COALESCE(sc.returned_centavos, 0) AS returned_centavos,
             COALESCE(sc.pending_centavos, 0) AS pending_centavos,
             COALESCE(sc.sale_count, 0) AS sale_count
      FROM cities ci
      LEFT JOIN sales_by_city sc ON sc.city_id = ci.id
      LEFT JOIN collections_by_city cc ON cc.city_id = ci.id
      WHERE ci.is_deleted = 0
      ORDER BY ci.nome COLLATE NOCASE, ci.estado COLLATE NOCASE
      ''',
      variables: [
        Variable<String>(startIso),
        Variable<String>(endIso),
        Variable<String>(startIso),
        Variable<String>(endIso),
      ],
    ).get();

    return rows
        .map(
          (row) => _CityFinancialSummary(
            name: row.read<String>('city_name'),
            state: row.read<String>('state'),
            soldCentavos: row.read<int>('sold_centavos'),
            collectedCentavos: row.read<int>('collected_centavos'),
            returnedCentavos: row.read<int>('returned_centavos'),
            pendingCentavos: row.read<int>('pending_centavos'),
            saleCount: row.read<int>('sale_count'),
          ),
        )
        .toList(growable: false);
  }

  Future<void> _refresh() async {
    final future = _loadSummary();
    setState(() => _summaryFuture = future);
    await future;
  }

  @override
  Widget build(BuildContext context) {
    final analysisRange =
        'De ${_formatDate(widget.startDate)} até ${_formatDate(widget.endDate)}';

    return Scaffold(
      extendBody: true,
      appBar: AppAppBar(
        title: 'Financeiro da Empresa',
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

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 132),
                  children: [
                    _AnalysisPeriodCard(range: analysisRange),
                    const SizedBox(height: 14),
                    for (final city in cities) _CitySummaryCard(city: city),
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

class _CityFinancialSummary {
  final String name;
  final String state;
  final int soldCentavos;
  final int collectedCentavos;
  final int returnedCentavos;
  final int pendingCentavos;
  final int saleCount;

  const _CityFinancialSummary({
    required this.name,
    required this.state,
    required this.soldCentavos,
    required this.collectedCentavos,
    required this.returnedCentavos,
    required this.pendingCentavos,
    required this.saleCount,
  });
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
                  _money(city.soldCentavos),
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
              icon: Icons.point_of_sale_outlined,
              label: 'Vendeu',
              value: _money(city.soldCentavos),
            ),
            _CityInfoRow(
              icon: Icons.call_received_rounded,
              label: 'Cobrou',
              value: _money(city.collectedCentavos),
            ),
            _CityInfoRow(
              icon: Icons.assignment_return_outlined,
              label: 'Devolveu',
              value: _money(city.returnedCentavos),
            ),
            _CityInfoRow(
              icon: Icons.shopping_bag_outlined,
              label: 'Tem vendido',
              value: '${city.saleCount} ${city.saleCount == 1 ? 'venda' : 'vendas'}',
            ),
            _CityInfoRow(
              icon: Icons.money_off_csred_outlined,
              label: 'Falta cobrar',
              value: _money(city.pendingCentavos),
              showDivider: false,
            ),
          ],
        ),
      ),
    );
  }
}

class _CityInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool showDivider;

  const _CityInfoRow({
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

class _AnalysisPeriodCard extends StatelessWidget {
  final String range;

  const _AnalysisPeriodCard({required this.range});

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
      child: Row(
        children: [
          Icon(Icons.date_range_outlined, size: 19, color: colors.primary),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              'Data da análise: $range',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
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

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

String _money(int centavos) {
  final parts = (centavos / 100).toStringAsFixed(2).split('.');
  final integer = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  return 'R\$ $integer,${parts.last}';
}
